---
name: verify
description: How to drive the Oracle transfer module by hand, without the test suites, and leave nothing behind.
---

- The surface is the package GWPKS_FTSERVICE, which fund-transfer-service calls. Run SQL with `bash tools/db/sql.sh file.sql`.
- Put `db/oracle/test/lib.sql` in the DECLARE part: NEW_ACCOUNT, ENTER, AUTHORIZE, AMEND, ACCOUNT_STATE, CONTRACT_STATE, EVENTS.
- End with ROLLBACK. GWTB_MSG_IN_LOG is saved in its own transaction, so then delete the rows whose REQUEST_PAYLOAD contains
  `TEST-FT-`, and COMMIT.
- Worth driving: enter, approve, retry, reverse; Khmer text; more decimals than the currency; two sessions on one account.
- End of day: set STTM_DATES.TODAY to a past working day in the transaction, then AEPKS_BRANCH_EOD.PR_RUN('LABADMIN', '001', ...).
  Never commit it.
