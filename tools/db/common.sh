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
