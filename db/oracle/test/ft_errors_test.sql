-- Every FT- error code that can be reached. Nothing may change when a transfer is refused.
DECLARE
    L_REF VARCHAR2(30);
    N     NUMBER;
@@lib.sql

    PROCEDURE RESET_ACCOUNTS IS
    BEGIN
        UPDATE STTM_CUST_ACCOUNT
           SET AC_STAT_BLOCK = 'N', AC_STAT_FROZEN = 'N', AC_STAT_DORMANT = 'N', AC_STAT_NO_DR = 'N', AC_STAT_NO_CR = 'N',
               RECORD_STAT = 'O'
         WHERE CUST_AC_NO IN (C_A, C_B);
    END RESET_ACCOUNTS;

    PROCEDURE DIRECT(P_TEST IN VARCHAR2, P_EXPECTED IN VARCHAR2, P_CR_AMOUNT IN NUMBER DEFAULT NULL,
                     P_RATE IN NUMBER DEFAULT NULL, P_PRODUCT IN VARCHAR2 DEFAULT NULL) IS
        R FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        R.SOURCE_CODE := 'MOBILE'; R.MAKER_ID := C_MAKER; R.DR_ACC_BRN := '001'; R.CR_ACC_BRN := '001';
        R.DR_ACCOUNT := C_A; R.CR_ACCOUNT := C_B; R.DR_CCY := 'KHR'; R.DR_AMOUNT := 1;
        R.CR_AMOUNT := P_CR_AMOUNT; R.EXCH_RATE := P_RATE; R.PRODUCT_CODE := P_PRODUCT;
        SAVEPOINT DIRECT_CASE;
        RUN_MAIN(FTPKS_FTDTRONL_MAIN.C_NEW, R);
        EQ(P_TEST, G_CODE, P_EXPECTED);
        ROLLBACK TO DIRECT_CASE;
    END DIRECT;
BEGIN
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B); NEW_ACCOUNT('TEST-FT-USD', 'USD');

    -- Entry
    ENTER(NULL, 1);                                  EQ('no source reference', G_CODE, 'FT-001');
    ENTER('12345678901234567', 1);                   EQ('source reference too long', G_CODE, 'FT-001');
    ENTER('E', NULL);                                EQ('no amount', G_CODE, 'FT-001');
    ENTER('E', 0);                                   EQ('zero amount', G_CODE, 'FT-002');
    ENTER('E', 1, P_CR => C_A);                      EQ('same account', G_CODE, 'FT-003');
    ENTER('E', 1, P_CCY => 'USD');                   EQ('other currency than the accounts', G_CODE, 'FT-006');
    ENTER('E', 1, P_CR => 'TEST-FT-USD');            EQ('two currencies', G_CODE, 'FT-006');
    ENTER('E', 1, P_CCY => 'THB');                   EQ('no product for the currency', G_CODE, 'FT-029');
    ENTER('E', 1, P_DR => 'NONE');                   EQ('unknown debit account', G_CODE, 'FT-020');
    ENTER('E', 1, P_CR => 'NONE');                   EQ('unknown credit account', G_CODE, 'FT-ACC-006');
    ENTER('E', 1, P_CR_BRN => '002');                EQ('account of another branch', G_CODE, 'FT-ACC-006');
    -- 002 and 003 have no row in ACTM_IB_SETUP.
    SAVEPOINT BRANCHES;
    ALLOW_BRANCH('002');
    NEW_ACCOUNT('TEST-FT-002', P_BRANCH => '002'); NEW_ACCOUNT('TEST-FT-003', P_BRANCH => '003');
    GWPKS_FTSERVICE.PR_NEW('E', '002', 'TEST-FT-002', '003', 'TEST-FT-003', 'KHR', 1, NULL, 'Test', C_MAKER, G_REF, G_CODE, G_TEXT);
    EQ('branches without GLs between them', G_CODE, 'FT-021');
    ROLLBACK TO BRANCHES;
    ENTER('E', 1, P_VALUE_DATE => TODAY + 1); EQ('future value date', G_CODE, 'FT-023');
    ENTER('E', 1, P_VALUE_DATE => TODAY - 1); EQ('past value date', G_CODE, 'FT-023');
    ENTER('E', 1, P_MAKER => 'NOBODY');              EQ('unknown maker', G_CODE, 'FT-026');
    ENTER('E', 900.01);                              EQ('above the balance less the minimum', G_CODE, 'FT-022');
    DIRECT('credit amount differs', 'FT-007', P_CR_AMOUNT => 2);
    DIRECT('rate zero', 'FT-005', P_RATE => 0);
    DIRECT('unknown product', 'FT-009', P_PRODUCT => 'NONE');
    DIRECT('product of another currency', 'FT-011', P_PRODUCT => 'IFTU');

    -- Account status, on the debit side (A) and the credit side (B)
    FOR R IN (SELECT 'AC_STAT_BLOCK' COL, 'FT-ACC-002' DR, 'FT-ACC-002' CR FROM DUAL UNION ALL
              SELECT 'AC_STAT_FROZEN', 'FT-ACC-002', 'FT-ACC-002' FROM DUAL UNION ALL
              SELECT 'AC_STAT_DORMANT', 'FT-ACC-002', 'FT-ACC-002' FROM DUAL UNION ALL
              SELECT 'AC_STAT_NO_DR', 'FT-ACC-003', NULL FROM DUAL UNION ALL
              SELECT 'AC_STAT_NO_CR', NULL, 'FT-ACC-004' FROM DUAL) LOOP
        FOR S IN (SELECT 'A' SIDE, C_A NO, R.DR EXPECTED FROM DUAL UNION ALL SELECT 'B', C_B, R.CR FROM DUAL) LOOP
            SAVEPOINT ONE_STATUS;
            EXECUTE IMMEDIATE 'UPDATE STTM_CUST_ACCOUNT SET ' || R.COL || ' = ''Y'' WHERE CUST_AC_NO = :1' USING S.NO;
            ENTER('S', 1);
            EQ(R.COL || ' on ' || S.SIDE, G_CODE, S.EXPECTED);
            ROLLBACK TO ONE_STATUS;
        END LOOP;
    END LOOP;
    UPDATE STTM_CUST_ACCOUNT SET RECORD_STAT = 'C' WHERE CUST_AC_NO = C_B;
    ENTER('S', 1);                                   EQ('closed account', G_CODE, 'FT-ACC-001');
    RESET_ACCOUNTS;

    SAVEPOINT SETUP_CASE;
    UPDATE STTM_CUSTOMER SET RECORD_STAT = 'C' WHERE CUSTOMER_NO = (SELECT CUST_NO FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = C_A);
    ENTER('S', 1);                                   EQ('customer closed', G_CODE, 'FT-CIF-001');
    ROLLBACK TO SETUP_CASE;
    UPDATE STTM_ACCOUNT_CLASS SET AUTH_STAT = 'U' WHERE ACCOUNT_CLASS = (SELECT ACCOUNT_CLASS FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = C_A);
    ENTER('S', 1);                                   EQ('account class not authorized', G_CODE, 'FT-ACC-005');
    ROLLBACK TO SETUP_CASE;
    UPDATE STTM_CUST_ACCOUNT SET DR_GL = NULL WHERE CUST_AC_NO = C_A;
    UPDATE STTM_ACCOUNT_CLASS SET DR_GL_LINE = NULL WHERE ACCOUNT_CLASS = (SELECT ACCOUNT_CLASS FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = C_A);
    UPDATE FTTM_BRANCH_PARAM SET RECORD_STAT = 'C' WHERE PARAM_CODE = 'CUST_DEP_GL_KHR';
    ENTER('S', 1);                                   EQ('no GL for the account', G_CODE, 'FT-008');
    ROLLBACK TO SETUP_CASE;

    -- Limits of the product
    SAVEPOINT LIMITS;
    UPDATE FTTM_LIMIT SET MIN_AMOUNT = 10, MAX_AMOUNT = 300, DAILY_LIMIT = 500 WHERE PRODUCT_CODE = 'IFTK' AND CURRENCY_CODE = 'KHR';
    ENTER('L1', 9.99);                               EQ('below the minimum', G_CODE, 'FT-014');
    ENTER('L2', 300.01);                             EQ('above the maximum', G_CODE, 'FT-015');
    ENTER('L3', 300);                                EQ('exactly the maximum', G_CODE, NULL);
    ENTER('L4', 200.01);                             EQ('above the daily limit', G_CODE, 'FT-016');
    ENTER('L5', 200);                                EQ('exactly the daily limit', G_CODE, NULL);
    ROLLBACK TO LIMITS;
    UPDATE FTTM_LIMIT SET RECORD_STAT = 'C' WHERE PRODUCT_CODE = 'IFTK';
    ENTER('L6', 1);                                  EQ('no limit set up', G_CODE, 'FT-032');
    ROLLBACK TO LIMITS;
    UPDATE STTM_CUST_ACCOUNT SET ACY_BLOCKED_AMOUNT = 800 WHERE CUST_AC_NO = C_A;
    ENTER('B1', 100.01);                             EQ('blocked money', G_CODE, 'FT-022');
    ENTER('B2', 100);                                EQ('all that is not blocked', G_CODE, NULL);
    ROLLBACK TO LIMITS;
    UPDATE GLTM_GLMASTER SET BLOCK = 'Y' WHERE GL_CODE = '211000002';
    ENTER('G1', 1);                                  EQ('blocked GL', G_CODE, 'FT-008');
    ROLLBACK TO LIMITS;
    SAVEPOINT PRODUCT_CASE;
    UPDATE FTTM_PRODUCT SET RECORD_STAT = 'C' WHERE PRODUCT_CODE = 'IFTK';
    ENTER('P1', 1);                                  EQ('product closed', G_CODE, 'FT-029');
    DIRECT('closed product named', 'FT-010', P_PRODUCT => 'IFTK');
    ROLLBACK TO PRODUCT_CASE;
    UPDATE FTTM_PRODUCT SET CHARGE_REQUIRED = 'Y' WHERE PRODUCT_CODE = 'IFTK';
    UPDATE FTTM_PRODUCT_CHARGE SET RECORD_STAT = 'C' WHERE PRODUCT_CODE = 'IFTK';
    ENTER('P2', 1);                                  EQ('product without its charge', G_CODE, 'FT-012');
    ROLLBACK TO PRODUCT_CASE;
    UPDATE FTTM_PRODUCT SET SETTLEMENT_REQUIRED = 'Y' WHERE PRODUCT_CODE = 'IFTK';
    ENTER('P3', 1);                                  EQ('product with settlement', G_CODE, 'FT-013');
    ROLLBACK TO PRODUCT_CASE;

    EQ('A unchanged by refused transfers', ACCOUNT_STATE(C_A), '1000/0/0');
    EQ('B unchanged by refused transfers', ACCOUNT_STATE(C_B), '1000/0/0');
    SELECT COUNT(*) INTO N FROM FTTB_CONTRACT_MASTER WHERE DR_ACCOUNT = C_A;
    EQ('no contract stored', N, 0);

    -- Authorization
    ENTER('D1', 500); L_REF := G_REF;                EQ('enter 500', G_CODE, NULL);
    ENTER('D1', 1);                                  EQ('source reference used', G_CODE, 'FT-017');
    ENTER('D2', 400.01);                             EQ('500 of 1000 is held', G_CODE, 'FT-022');
    AUTHORIZE(L_REF, C_MAKER);                       EQ('maker authorizes', G_CODE, 'FT-025');
    AUTHORIZE(L_REF, 'NOBODY');                      EQ('unknown checker', G_CODE, 'FT-026');
    AUTHORIZE('NONE');                               EQ('unknown transfer', G_CODE, 'FT-019');
    UPDATE STTM_CUST_ACCOUNT SET AC_STAT_FROZEN = 'Y' WHERE CUST_AC_NO = C_B;
    AUTHORIZE(L_REF);                                EQ('B frozen since entry', G_CODE, 'FT-ACC-002');
    RESET_ACCOUNTS;
    UPDATE STTM_CUST_ACCOUNT SET ACY_CURR_BALANCE = 599, ACY_AVL_BAL = 599 WHERE CUST_AC_NO = C_A;
    AUTHORIZE(L_REF);                                EQ('money gone since entry', G_CODE, NULL);
    EQ('waits for money', CONTRACT_STATE(L_REF), 'FUNDING_EXCEPTION/A/A/AUTHORIZED');
    EQ('still held', ACCOUNT_STATE(C_A), '599/500/0');
    UPDATE STTM_CUST_ACCOUNT SET ACY_CURR_BALANCE = 1000, ACY_AVL_BAL = 1000 WHERE CUST_AC_NO = C_A;
    AUTHORIZE(L_REF);                                EQ('money is back', G_CODE, NULL);
    ENTER('V', 100); L_REF := G_REF;
    UPDATE FTTB_CONTRACT_MASTER SET VALUE_DATE = VALUE_DATE - 1 WHERE CONTRACT_REF_NO = L_REF;
    AUTHORIZE(L_REF);                                EQ('value date passed', G_CODE, 'FT-028');

    FINISH('ft_errors_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
