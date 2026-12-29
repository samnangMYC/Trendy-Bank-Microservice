# Shared settings of the database scripts. Source this file, do not run it.
DB_CONTAINER=trendy-commercial-banking-oracle
DB_USER=BANKING_DEV
DB_SERVICE=FREEPDB1_DEV
DB_DIRECTORY=FCC_BACKUP
DB_BACKUP_PATH=/opt/oracle/oradata/fcc_backup
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

# The password comes from BANKING_DB_PASSWORD, otherwise from the account-service configuration.
db_password() {
    if [ -n "${BANKING_DB_PASSWORD:-}" ]; then printf '%s' "$BANKING_DB_PASSWORD"; return; fi
    tr -d '\r' < "$ROOT/account-service/src/main/resources/application.yml" \
        | sed -nE 's/^ +password: *//p' | head -1 \
        | sed -E 's/^\$\{[A-Z_]+:(.*)\}$/\1/; s/^"(.*)"$/\1/; s/^'"'"'(.*)'"'"'$/\1/' | tr -d '\n'
}

# Runs expdp or impdp as BANKING_DEV:  pump <program> <parameter>...
# The login goes into a private temporary file in the container, so that no process list shows it.
pump() {
    { printf 'USERID=%s/"%s"@//localhost:1521/%s\nDIRECTORY=%s\n' "$DB_USER" "$(db_password)" "$DB_SERVICE" "$DB_DIRECTORY"
      printf '%s\n' "${@:2}"; } | MSYS_NO_PATHCONV=1 docker exec -i "$DB_CONTAINER" bash -c \
        'umask 077; f=$(mktemp); trap "rm -f $f" EXIT; cat > "$f"; "$0" PARFILE="$f" < /dev/null 2>&1' "$1"
}
