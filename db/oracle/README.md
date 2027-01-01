# Oracle packages of Trendy Bank

Install or update: `bash tools/db/sql.sh --strict db/oracle/install.sql`.
Test: `bash tools/db/sql.sh --strict db/oracle/test/run_all.sql`. The tests roll back what they do.
Tables and who uses them: [INVENTORY.md](INVENTORY.md).

## Every working day

    bash tools/db/end-of-day.sh USER

This closes the day and opens the next working day in all branches. **The business date moves only here.** Until it runs,
new transfers get the date of the old day. It refuses while transfers or reversals wait for a checker.
Holidays come from STTM_LCL_HOLIDAY and STTM_CCY_HOLIDAY. A year without a row there has only weekends as holidays.

## Packages of a transfer

| Package | Job |
|---|---|
| GWPKS_FTSERVICE | The only entrance for the API. Logs each new request in GWTB_MSG_IN_LOG |
| FTPKS_FTDTRONL_MAIN | Runs the stages of an action and undoes them on an error |
| FTPKS_FTDTRONL_KERNEL | The rules: fields, accounts, value date, limits, balance, similar transfers |
| FTPKS_FTDTRONL_CUSTOM | Empty hooks for rules of this bank |
| FTPKS_FTDTRONL_SERVICES | Saves the contract and changes its status |
| FTPKS_FTDTRONL_OVERRIDE | Ignore, override or error, and the confirmation of overrides |
| FTPKS_FTDTRONL_APPROVAL | Rights of the checker, re-key, approval levels |
| FTPKS_FTDTRONL_CHARGE, _SOURCE, _ADVICE | Fees and tax; channels; texts for the customer |
| FTPKS_FTDTRONL_REVERSAL, _AUTOBOOK | Reversal by two users; posting of future-dated transfers |
| ACPKS_FTDTRONL, GLPKS_FTDTRONL | Entries and balances of accounts; journals and balances of the ledger |
| ACPKS_RECON | Daily reconciliation |
| AEPKS_BRANCH_EOD, STPKS_BRANCH_DAY | End of day; business date, holidays and stage of a branch |
| SMPKS_USER | Is the user active, and allowed in this branch, for this product and this amount |

The names OVERRIDE, APPROVAL, ADVICE, CHARGE, SOURCE, REVERSAL, AUTOBOOK and AEPKS_BRANCH_EOD are ours, not Oracle's.

## Status of a transfer

| Status | Meaning | Next |
|---|---|---|
| HOLD | Saved, not complete | amend, delete |
| CAPTURED | Waits for a checker; the amount is held | authorize, reject, amend, delete |
| REJECTED | Back to the maker (final for a channel) | amend, delete |
| PENDING_RELEASE | Approved, waits for its value date | Autobook, reject |
| FUNDING_EXCEPTION | Approved, but the money is not there | authorize again, reject |
| PROCESSED | Posted | reversal |
| CANCELLED, REVERSED | Final | |

## Settings of the bank

These start switched off, so that transfers work as before. Change the row, no code.

| Setting | Where |
|---|---|
| Past and future value dates | FTTM_PRODUCT_PREF.BACK_VALUE_DAYS, FUTURE_VALUE_DAYS |
| Value date on a holiday: E refuses, N moves it to the next working day | FTTM_PRODUCT_PREF.HOLIDAY_ACTION |
| Warn about a similar transfer of the last days | FTTM_PRODUCT_PREF.SIMILAR_DAYS, SIMILAR_FIELDS |
| Fields that the checker types again: AMOUNT, VALUE_DATE, DR_ACCOUNT, CR_ACCOUNT | FTTM_PRODUCT_PREF.REKEY_FIELDS |
| Several approvals from an amount on | FTTM_APPROVAL_LEVEL |
| Message as error E, override O or ignored I | FTTM_MESSAGE.MESSAGE_TYPE |
| Channel posts small amounts without a checker | FTTM_SOURCE_PREF.AUTO_AUTH_LIMIT |

Always active: the branches and products of a user (SMTB_USER_BRANCHES, SMTB_USER_PRODUCTS) and the highest amount to
enter and to authorize (SMTB_USER.MAX_TXN_AMT and MAX_AUTH_AMT, in USD).
Entries and advices of a product: FTTM_PRODUCT_ENTRY and FTTM_PRODUCT_ADVICE. A new product needs rows there, in
FTTM_PRODUCT, FTTM_PRODUCT_PREF and FTTM_LIMIT, and in SMTB_USER_PRODUCTS for its users.

## Not built

Of the 58 steps in `tools/flexcube-refactor/steps58.md`: the bank screen (2.1), two currencies in one transfer (3.3, refused
with FT-006), netting groups (3.8), and reporting codes and the choice of advices per contract (3.9).
Advices are written to MSTB_DLY_MSG_OUT. Nothing sends them to the customer yet.
