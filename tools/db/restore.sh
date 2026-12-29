#!/usr/bin/env bash
# Replaces everything in BANKING_DEV by a backup. Use restore.ps1 of the refactor, which makes a new
# backup first and asks for confirmation. The scheduled runs are not allowed to start this.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
export MSYS_NO_PATHCONV=1
NAME=${1:?name of the backup}
[[ "$NAME" =~ ^[A-Za-z0-9_]+$ ]] || { echo "Use letters, digits and _ only." >&2; exit 2; }
docker exec "$DB_CONTAINER" test -s "$DB_BACKUP_PATH/$NAME.dmp" || { echo "Backup $NAME.dmp does not exist." >&2; exit 1; }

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
{ printf 'USERID=%s/"%s"@//localhost:1521/%s\nDIRECTORY=%s\n' "$DB_USER" "$(db_password)" "$DB_SERVICE" "$DB_DIRECTORY"
  printf 'SCHEMAS=%s\nDUMPFILE=%s.dmp\nLOGFILE=%s_restore.log\n' "$DB_USER" "$NAME" "$NAME"; } \
    | docker exec -i "$DB_CONTAINER" impdp PARFILE=/dev/stdin 2>&1 | grep -E 'ORA-|UDI-|successfully|completed'
{ connect; echo "SELECT 'Restored: '||COUNT(*)||' tables' FROM USER_TABLES;"; echo EXIT; } | docker exec -i "$DB_CONTAINER" sqlplus -S /nolog
