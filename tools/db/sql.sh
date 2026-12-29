#!/usr/bin/env bash
# Runs SQL as BANKING_DEV in the local Oracle container.
#   bash tools/db/sql.sh [--strict] [--out db/oracle/<file>] file.sql      or the SQL on standard input
# --strict stops at the first error, rolls back what is not committed, and returns an exit code.
# Work is only kept when the script says COMMIT (DDL commits by itself). @file and @@file lines are
# replaced by the file, relative to the file that names them.
# Refused, because the refactor may not delete anything: see REFUSED below.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

STRICT=0; OUT=
while :; do case "${1:-}" in
    --strict) STRICT=1; shift ;;
    --out)    OUT=${2:?file}; shift 2
              case "$OUT" in *..*|/*|?:*) echo "--out needs a path below db/oracle/" >&2; exit 2 ;; db/oracle/*) OUT="$ROOT/$OUT" ;; *) echo "--out needs a path below db/oracle/" >&2; exit 2 ;; esac ;;
    *) break ;;
esac; done
[ -n "$OUT" ] && { mkdir -p "$(dirname "$OUT")" && exec > "$OUT"; }
SQL=$(mktemp) || exit 2
trap 'rm -f "$SQL"' EXIT

expand() {   # file, folder of the file, depth
    local line name
    [ "$3" -gt 5 ] && { echo "Includes are nested too deeply: $1" >&2; return 1; }
    while IFS= read -r line || [ -n "$line" ]; do
        line=${line%$'\r'}
        if [[ "$line" =~ ^[[:space:]]*@@?[[:space:]]*([^[:space:]\;]+) ]]; then
            name="$2/${BASH_REMATCH[1]}"
            [ -f "$name" ] || { echo "File not found: $name" >&2; return 1; }
            expand "$name" "$(dirname "$name")" $(($3 + 1)) || return 1
        else
            printf '%s\n' "$line"
        fi
    done < "$1"
}

if [ $# -gt 0 ]; then
    [ -f "$1" ] || { echo "File not found: $1" >&2; exit 2; }
    expand "$1" "$(dirname "$1")" 0 > "$SQL" || exit 2
else
    expand /dev/stdin . 0 > "$SQL" || exit 2
fi

REFUSED='\b(DROP +(TABLE|USER|COLUMN|SEQUENCE|TABLESPACE|DIRECTORY)|TRUNCATE +(TABLE|CLUSTER)|SET +UNUSED|ALTER +(USER|SYSTEM|DATABASE|PLUGGABLE)|CREATE +USER|(GRANT|REVOKE) +[A-Z_, ]+ +(ON|TO|FROM))\b|\bDROP *\(|\bAS +SYS[A-Z]+\b'
FOUND=$(tr '\n\t' '  ' < "$SQL" | tr -s ' ' | grep -oiE "$REFUSED" | sort -u)
FOUND+=$(grep -iE '^[[:space:]]*(CONN(E|EC|ECT)?|HO(S|ST)?|START|SPO(O|OL)?|PASSW(O|OR|ORD)?)([[:space:]]|$)|^[[:space:]]*!' "$SQL" | grep -viE "^[[:space:]]*(CONNECT +BY|START +WITH)")
if [ -n "$FOUND" ]; then
    printf 'REFUSED, nothing was run. Not allowed here:\n%s\n' "$FOUND" >&2
    exit 3
fi

{
    printf 'WHENEVER SQLERROR EXIT FAILURE\nWHENEVER OSERROR EXIT FAILURE\nCONNECT %s/"%s"@//localhost:1521/%s\n' \
        "$DB_USER" "$(db_password)" "$DB_SERVICE"
    [ $STRICT = 1 ] && echo 'WHENEVER SQLERROR EXIT FAILURE ROLLBACK' || echo 'WHENEVER SQLERROR CONTINUE'
    printf 'SET EXITCOMMIT OFF\nSET LINESIZE 4000 PAGESIZE 0 TRIMSPOOL ON FEEDBACK OFF LONG 9000000 LONGCHUNKSIZE 32767 TAB OFF SQLBLANKLINES ON DEFINE OFF SERVEROUTPUT ON SIZE UNLIMITED\n'
    cat "$SQL"
    printf '\nEXIT\n'
} | MSYS_NO_PATHCONV=1 docker exec -i "$DB_CONTAINER" sqlplus -S /nolog
