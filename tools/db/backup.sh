#!/usr/bin/env bash
# Exports the schema BANKING_DEV:   bash tools/db/backup.sh <name>
# Writes <name>.dmp in the container and checks that the file can be read.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
export MSYS_NO_PATHCONV=1
NAME=${1:?name of the backup}
[[ "$NAME" =~ ^[A-Za-z0-9_]+$ ]] || { echo "Use letters, digits and _ only." >&2; exit 2; }

pump() {   # program, parameters
    { printf 'USERID=%s/"%s"@//localhost:1521/%s\nDIRECTORY=%s\n' "$DB_USER" "$(db_password)" "$DB_SERVICE" "$DB_DIRECTORY"
      printf '%s\n' "${@:2}"; } | docker exec -i "$DB_CONTAINER" "$1" PARFILE=/dev/stdin 2>&1
}

pump expdp "SCHEMAS=$DB_USER" "DUMPFILE=$NAME.dmp" "LOGFILE=$NAME.log" "FLASHBACK_TIME=SYSTIMESTAMP" \
    | grep -E 'ORA-|UDE-|successfully|completed' | tail -5
[ "${PIPESTATUS[0]}" = 0 ] || { echo "BACKUP FAILED" >&2; exit 1; }
# SQLFILE only lists what an import would do.
pump impdp "DUMPFILE=$NAME.dmp" "SQLFILE=$NAME.sql" "LOGFILE=${NAME}_check.log" > /dev/null \
    || { echo "BACKUP CANNOT BE READ" >&2; exit 1; }
TABLES=$(docker exec "$DB_CONTAINER" grep -c '^CREATE TABLE' "$DB_BACKUP_PATH/$NAME.sql")
BODIES=$(docker exec "$DB_CONTAINER" grep -ciE '^CREATE.* PACKAGE BODY' "$DB_BACKUP_PATH/$NAME.sql")
echo "Backup $NAME.dmp is readable: $TABLES tables, $BODIES package bodies."
[ "$TABLES" -gt 0 ] && [ "$BODIES" -gt 0 ]
