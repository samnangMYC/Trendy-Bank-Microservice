-- Installs or updates all packages and views, in the order they need each other. It can be run again at any time:
--   bash tools/db/sql.sh --strict db/oracle/install.sql
-- An empty schema needs the files of baseline/ first, in the order of their numbers.
@@common/DEBUG.sql
@@common/SMPKS_USER.sql
@@common/STPKS_BRANCH_DAY.sql
@@common/STTM_DATES_start.sql
@@common/GWPKS_MSG_LOG.sql
@@common/PKG_ROLE_MAINTENANCE.sql
@@common/PKG_USER_MAINTENANCE.sql
@@common/FCUBS_SWIFT_LAB_PKG.sql

@@fund-transfer/00_tables.sql
@@fund-transfer/01_reference_data.sql
@@fund-transfer/02_FTPKS_FTDTRONL_MAIN.pks
@@fund-transfer/03_FTPKS_FTDTRONL_UTILS.sql
@@fund-transfer/03a_GLPKS_FTDTRONL.sql
@@fund-transfer/03b_FTPKS_FTDTRONL_CHARGE.sql
@@fund-transfer/03c_FTPKS_FTDTRONL_SOURCE.sql
@@fund-transfer/03d_FTPKS_FTDTRONL_OVERRIDE.sql
@@fund-transfer/03e_FTPKS_FTDTRONL_APPROVAL.sql
@@fund-transfer/03f_FTPKS_FTDTRONL_ADVICE.sql
@@fund-transfer/04_ACPKS_FTDTRONL.sql
@@fund-transfer/05_FTPKS_FTDTRONL_KERNEL.sql
@@fund-transfer/06_FTPKS_FTDTRONL_CUSTOM.sql
@@fund-transfer/07_FTPKS_FTDTRONL_SERVICES.sql
@@fund-transfer/08_FTPKS_FTDTRONL_MAIN.pkb
@@fund-transfer/08a_FTPKS_FTDTRONL_REVERSAL.sql
@@fund-transfer/08b_FTPKS_FTDTRONL_AUTOBOOK.sql
@@fund-transfer/09_GWPKS_FTSERVICE.sql
@@fund-transfer/10_ACPKS_RECON.sql
@@fund-transfer/11_VW_FT_CONTRACT.sql

@@eod/AEPKS_BRANCH_EOD.sql

@@account/02_STPKS_ACCOUNT.sql
@@account/03_CSPKS_ACCT_REQUEST.sql
@@account/04_STPKS_STDSTCHN.sql
@@account/05_STPKS_STDACLOS.sql
@@account/06_PKG_ACCOUNT_SERVICING.pks
@@account/06_PKG_ACCOUNT_SERVICING.pkb
@@account/PKG_ACCOUNT_MAINTENANCE.sql
@@account/STPKS_STDCUSAC_KERNEL.sql
@@account/STPKS_STDCUSAC_MAIN.sql

@@customer/PKG_CUSTOMER_MAINTENANCE.sql
@@customer/PKG_CUSTOMER_SERVICING.sql
@@customer/STPKS_STDCIFD_MAIN.sql
@@customer/STPKS_STDCIFD_WS.sql

SELECT 'INVALID ' || OBJECT_TYPE || ' ' || OBJECT_NAME FROM USER_OBJECTS WHERE STATUS <> 'VALID' ORDER BY 1;
