-- Transfers between branches, GL balances, and the daily reconciliation.
DECLARE
    L_REF VARCHAR2(30);
    L     VARCHAR2(4000);
    N     NUMBER;
    L_RUN NUMBER;
    L_OLD VARCHAR2(4000);
    L_TODAY DATE := STPKS_BRANCH_DAY.FN_TODAY('001');
@@lib.sql

    FUNCTION LINES(P_REF IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT LISTAGG(D.BRANCH_CODE || ' ' || D.DR_CR || ' ' || D.GL_CODE, '; ') WITHIN GROUP (ORDER BY D.JOURNAL_NO, D.LINE_NO)
          INTO L FROM GLTB_JOURNAL_DETAIL D WHERE D.REFERENCE_NO = P_REF;
        RETURN L;
    END LINES;

    FUNCTION GL_DAY(P_BRANCH IN VARCHAR2, P_GL IN VARCHAR2, P_CCY IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT MAX(B.PERIOD_DEBIT || '/' || B.PERIOD_CREDIT || '/' || B.CLOSING_BALANCE || ' '
                   || H.DEBIT_MOVEMENT || '/' || H.CREDIT_MOVEMENT || '/' || H.CLOSING_BALANCE)
          INTO L
          FROM GLTB_ACCOUNT_BALANCE B
          JOIN GLTB_BALANCE_HISTORY H
            ON H.BRANCH_CODE = B.BRANCH_CODE AND H.GL_CODE = B.GL_CODE AND H.CURRENCY_CODE = B.CURRENCY_CODE
         WHERE B.BRANCH_CODE = P_BRANCH AND B.GL_CODE = P_GL AND B.CURRENCY_CODE = P_CCY
           AND H.BALANCE_DATE = L_TODAY AND B.FINANCIAL_YEAR || B.PERIOD_CODE = TO_CHAR(L_TODAY, 'YYYYMM');
        RETURN L;
    END GL_DAY;

    -- The differences of a new run: check, branch, currency, expected and actual
    FUNCTION RECON RETURN VARCHAR2 IS
    BEGIN
        ACPKS_RECON.PR_RUN(TODAY, C_CHECKER, L_RUN, N);
        SELECT LISTAGG(CHECK_CODE || ' ' || BRANCH_CODE || ' ' || CURRENCY_CODE || ' ' || EXPECTED || ' ' || ACTUAL, '; ')
                   WITHIN GROUP (ORDER BY CHECK_CODE, BRANCH_CODE, CURRENCY_CODE)
          INTO L FROM ACTB_RECON_BREAK WHERE RUN_ID = L_RUN;
        RETURN L;
    END RECON;
BEGIN
    ALLOW_BRANCH('002');
    SAVEPOINT START_;
    FOR R IN (SELECT 'KHR' CCY, '211000002' DEP, '231000001' DUE_TO, '141000001' DUE_FROM FROM DUAL UNION ALL
              SELECT 'USD', '211000003', '231000002', '141000002' FROM DUAL) LOOP
        NEW_ACCOUNT(C_A, R.CCY); NEW_ACCOUNT(C_B, R.CCY, P_BRANCH => '002');
        ENTER('I1', 100, R.CCY, P_CR_BRN => '002'); L_REF := G_REF;
        EQ(R.CCY || ' enter to another branch', G_CODE, NULL);
        AUTHORIZE(L_REF);
        EQ(R.CCY || ' authorize', G_CODE, NULL);
        EQ(R.CCY || ' A', ACCOUNT_STATE(C_A), '900/0/0');
        EQ(R.CCY || ' B', ACCOUNT_STATE(C_B), '1100/0/0');
        EQ(R.CCY || ' four GL lines', LINES(L_REF),
            '001 D ' || R.DEP || '; 001 C ' || R.DUE_TO || '; 002 D ' || R.DUE_FROM || '; 002 C ' || R.DEP);
        REVERSE_(L_REF);
        EQ(R.CCY || ' reverse', G_CODE, NULL);
        EQ(R.CCY || ' reversed lines', SUBSTR(LINES(L_REF), 69),
            '002 D ' || R.DEP || '; 002 C ' || R.DUE_FROM || '; 001 D ' || R.DUE_TO || '; 001 C ' || R.DEP);
        EQ(R.CCY || ' A has it back', ACCOUNT_STATE(C_A), '1000/0/0');

        -- From the second branch of the setup to the first
        GWPKS_FTSERVICE.PR_NEW('I2', '002', C_B, '001', C_A, R.CCY, 50, NULL, 'Test', C_MAKER, L_REF, G_CODE, G_TEXT);
        AUTHORIZE(L_REF);
        EQ(R.CCY || ' other direction', G_CODE, NULL);
        EQ(R.CCY || ' other direction, lines', LINES(L_REF),
            '002 D ' || R.DEP || '; 002 C ' || R.DUE_TO || '; 001 D ' || R.DUE_FROM || '; 001 C ' || R.DEP);
        ROLLBACK TO START_;
    END LOOP;

    -- One GL on both sides, twice on one day
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    DELETE GLTB_BALANCE_HISTORY WHERE GL_CODE = '211000002'; DELETE GLTB_ACCOUNT_BALANCE WHERE GL_CODE = '211000002';
    INSERT INTO GLTB_ACCOUNT_BALANCE(BRANCH_CODE, GL_CODE, CURRENCY_CODE, FINANCIAL_YEAR, PERIOD_CODE, CLOSING_BALANCE)
    VALUES('001', '211000002', 'KHR', '2020', '12', -70);
    ENTER('G1', 10); AUTHORIZE(G_REF); ENTER('G2', 5); AUTHORIZE(G_REF);
    EQ('GL balance, carried forward', GL_DAY('001', '211000002', 'KHR'), '15/15/-70 15/15/-70');
    ROLLBACK TO START_;

    -- An unbalanced journal is refused.
    DECLARE
        P GLPKS_FTDTRONL.TY_LINES;
    BEGIN
        P(1).LINE_NO := 1; P(1).BRANCH_CODE := '001'; P(1).GL_CODE := '211000002'; P(1).DRCR := 'D'; P(1).FCY_AMOUNT := 1; P(1).LCY_AMOUNT := 1;
        P(2) := P(1); P(2).LINE_NO := 2; P(2).BRANCH_CODE := '002'; P(2).DRCR := 'C';
        GLPKS_FTDTRONL.PR_POST('TEST', '001', 'KHR', C_MAKER, 'Test', P);
        EQ('branches out of balance', 'posted', 'refused');
    EXCEPTION WHEN OTHERS THEN EQ('branches out of balance', SQLCODE, -20052);
    END;

    -- Reconciliation: what is open today stays, transfers add nothing.
    NEW_ACCOUNT(C_A, P_BALANCE => 1000); NEW_ACCOUNT(C_B, P_BALANCE => 0);
    L_OLD := RECON;
    ENTER('C1', 100); ENTER('C2', 200); AUTHORIZE(G_REF); L_REF := G_REF;
    EQ('transfers cause no difference', RECON, L_OLD);

    -- A balance changed without an entry, a hold without a transfer, a lost journal line
    SELECT COUNT(*) INTO N FROM ACTB_RECON_BREAK WHERE RUN_ID = L_RUN AND CHECK_CODE = 'BALANCE' AND BRANCH_CODE = '001' AND CURRENCY_CODE = 'KHR';
    UPDATE STTM_CUST_ACCOUNT SET ACY_UNAUTH_DR = ACY_UNAUTH_DR + 7 WHERE CUST_AC_NO = C_A;
    UPDATE GLTB_JOURNAL_DETAIL SET FCY_AMOUNT = 199 WHERE REFERENCE_NO = L_REF AND DR_CR = 'C';
    L := RECON;
    EQ('hold without a transfer', REGEXP_SUBSTR(L, 'HOLD_DR[^;]*'), 'HOLD_DR 001 KHR 100 107');
    EQ('journal out of balance', REGEXP_SUBSTR(L, 'JOURNAL[^;]*'), 'JOURNAL 001 KHR 200 199');
    EQ('entry differs from the journal', REGEXP_SUBSTR(L, 'ENTRIES[^;]*'), 'ENTRIES 001 KHR 200 199');

    -- A complete ledger gives no BALANCE difference.
    DELETE GLTB_ACCOUNT_BALANCE;
    INSERT INTO GLTB_ACCOUNT_BALANCE(BRANCH_CODE, GL_CODE, CURRENCY_CODE, FINANCIAL_YEAR, PERIOD_CODE, CLOSING_BALANCE)
    SELECT BRANCH_CODE, CASE CCY WHEN 'KHR' THEN '211000002' ELSE '211000003' END, CCY, '2026', '01', -SUM(ACY_CURR_BALANCE)
      FROM STTM_CUST_ACCOUNT GROUP BY BRANCH_CODE, CCY;
    EQ('complete ledger', REGEXP_SUBSTR(RECON, 'BALANCE[^;]*'), NULL);
    UPDATE STTM_CUST_ACCOUNT SET ACY_CURR_BALANCE = ACY_CURR_BALANCE + 1 WHERE CUST_AC_NO = C_A;
    EQ('balance without an entry', REGEXP_COUNT(RECON, 'BALANCE'), 1);

    SELECT MIN(BREAK_ID) INTO N FROM ACTB_RECON_BREAK WHERE RUN_ID = L_RUN;
    ACPKS_RECON.PR_CLOSE_BREAK(N, C_CHECKER, 'Explained');
    SELECT STATUS || ' ' || CLOSED_BY INTO L FROM ACTB_RECON_BREAK WHERE BREAK_ID = N;
    EQ('close a difference', L, 'CLOSED ' || C_CHECKER);
    BEGIN
        ACPKS_RECON.PR_CLOSE_BREAK(N, C_CHECKER, 'Again');
        EQ('close it twice', 'closed', 'refused');
    EXCEPTION WHEN OTHERS THEN EQ('close it twice', SQLCODE, -20102);
    END;

    FINISH('ft_ledger_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
