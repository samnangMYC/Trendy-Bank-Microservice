#!/usr/bin/env bash
# Run once, by yourself. It uses the database administrator inside the local container to create a
# folder for backups and lets BANKING_DEV write to it. It changes nothing else.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
export MSYS_NO_PATHCONV=1
docker exec "$DB_CONTAINER" mkdir -p "$DB_BACKUP_PATH"
docker exec -i "$DB_CONTAINER" sqlplus -S / as sysdba <<SQL
WHENEVER SQLERROR EXIT FAILURE
ALTER SESSION SET CONTAINER = $DB_SERVICE;
CREATE OR REPLACE DIRECTORY $DB_DIRECTORY AS '$DB_BACKUP_PATH';
GRANT READ, WRITE ON DIRECTORY $DB_DIRECTORY TO $DB_USER;
EXIT
SQL
echo "Done. Backups go to $DB_BACKUP_PATH in the container."
