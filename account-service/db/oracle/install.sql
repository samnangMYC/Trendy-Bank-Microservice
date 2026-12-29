-- Installs the account packages. Run it in this folder, as the schema owner:
--   sqlplus <user>@<database> @install.sql
-- Needs the transfer packages 02 to 08 of fund-transfer-service/db/oracle. The specification of
-- PKG_ACCOUNT_SERVICING must exist already; it is not changed here.
SET DEFINE OFF
SET SQLBLANKLINES ON
WHENEVER SQLERROR EXIT FAILURE

@@01_SMPKS_USER.sql
@@02_STPKS_ACCOUNT.sql
@@03_CSPKS_ACCT_REQUEST.sql
@@04_STPKS_STDSTCHN.sql
@@05_STPKS_STDACLOS.sql
@@06_PKG_ACCOUNT_SERVICING.pkb
@@../../../fund-transfer-service/db/oracle/09_GWPKS_FTSERVICE.sql

-- Must return no rows.
SELECT NAME, TYPE, LINE, TEXT
  FROM USER_ERRORS
 WHERE NAME IN ('SMPKS_USER', 'STPKS_ACCOUNT', 'CSPKS_ACCT_REQUEST', 'STPKS_STDSTCHN',
                'STPKS_STDACLOS', 'PKG_ACCOUNT_SERVICING', 'GWPKS_FTSERVICE')
 ORDER BY NAME, TYPE, SEQUENCE;
