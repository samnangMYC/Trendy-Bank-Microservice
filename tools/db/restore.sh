#!/usr/bin/env bash
# Replaces everything in BANKING_DEV by a backup. Use restore.ps1 of the refactor, which makes a new
# backup first and asks for confirmation. The scheduled runs are not allowed to start this.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
export MSYS_NO_PATHCONV=1
NAME=${1:?name of the backup}
[[ "$NAME" =~ ^[A-Za-z0-9_]+$ ]] || { echo "Use letters, digits and _ only." >&2; exit 2; }
docker exec "$DB_CONTAINER" test -s "$DB_BACKUP_PATH/$NAME.dmp" || { echo "Backup $NAME.dmp does not exist." >&2; exit 1; }

pump impdp "DUMPFILE=$NAME.dmp" "SQLFILE=$NAME.sql" "LOGFILE=${NAME}_check.log" > /dev/null || { echo "The backup cannot be read. Nothing was changed." >&2; exit 1; }
connect() { printf 'WHENEVER SQLERROR EXIT FAILURE\nCONNECT %s/"%s"@//localhost:1521/%s\nSET FEEDBACK OFF PAGESIZE 0\n' "$DB_USER" "$(db_password)" "$DB_SERVICE"; }
{ connect; cat <<'SQL'; } | docker exec -i "$DB_CONTAINER" sqlplus -S /nolog || { echo "Could not empty the schema." >&2; exit 1; }
BEGIN
    FOR R IN (SELECT OBJECT_NAME, OBJECT_TYPE
                FROM USER_OBJECTS
               WHERE OBJECT_TYPE IN ('PACKAGE', 'VIEW', 'PROCEDURE', 'FUNCTION', 'TRIGGER', 'SYNONYM', 'TABLE', 'SEQUENCE', 'TYPE')
                 AND GENERATED = 'N' AND OBJECT_NAME NOT LIKE 'BIN$%'
               ORDER BY DECODE(OBJECT_TYPE, 'TABLE', 2, 'SEQUENCE', 3, 'TYPE', 4, 1)) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'DROP ' || R.OBJECT_TYPE || ' "' || R.OBJECT_NAME || '"'
                || CASE R.OBJECT_TYPE WHEN 'TABLE' THEN ' CASCADE CONSTRAINTS PURGE' WHEN 'TYPE' THEN ' FORCE' END;
        EXCEPTION
            WHEN OTHERS THEN
                -- Already gone together with another object.
                IF SQLCODE NOT IN (-942, -2289, -4043, -4080) THEN RAISE; END IF;
        END;
    END LOOP;
END;
/
EXIT
SQL
RESULT=$(pump impdp "SCHEMAS=$DB_USER" "DUMPFILE=$NAME.dmp" "LOGFILE=${NAME}_restore.log"); CODE=$?
ERRORS=$(printf "%s\n" "$RESULT" | grep -E "ORA-|UDI-" | grep -v ORA-39082)   # 39082: a package that was already invalid
{ connect; echo "SELECT 'Restored: '||COUNT(*)||' tables' FROM USER_TABLES;"; echo EXIT; } | docker exec -i "$DB_CONTAINER" sqlplus -S /nolog
if [ -n "$ERRORS" ] || { [ $CODE != 0 ] && [ $CODE != 5 ]; }; then
    printf "The import reported errors:\n%s\n" "$ERRORS" >&2; exit 1
fi
