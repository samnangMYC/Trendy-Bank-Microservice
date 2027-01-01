#!/usr/bin/env bash
# Closes the day and opens the next working day. The business date only moves when this is run.
#   bash tools/db/end-of-day.sh USER [BRANCH]      without a branch: all open branches
# The user must be active and allowed in each branch. After an error, correct its cause and run it again: it
# continues at the stage that failed.
set -uo pipefail
[[ "${1:-}" =~ ^[A-Za-z0-9_]{1,12}$ && "${2:-}" =~ ^[A-Za-z0-9]{0,3}$ ]] || { sed -n '2,5p' "$0" | cut -c3- >&2; exit 2; }
bash "$(dirname "${BASH_SOURCE[0]}")/sql.sh" --strict <<SQL
DECLARE
    L_CODE VARCHAR2(4000);
    L_TEXT VARCHAR2(4000);
BEGIN
    AEPKS_BRANCH_EOD.PR_RUN('$1', '${2:-}', L_CODE, L_TEXT);
    COMMIT;   -- Also after an error: the finished stages and the error are kept
    IF L_CODE IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(-20000, L_CODE || ' ' || L_TEXT);
    END IF;
END;
/
SELECT 'Branch ' || D.BRANCH_CODE || ' is open on ' || TO_CHAR(D.TODAY, 'YYYY-MM-DD')
  FROM STTM_DATES D WHERE D.BRANCH_CODE = NVL('${2:-}', D.BRANCH_CODE) ORDER BY D.BRANCH_CODE;
SQL
