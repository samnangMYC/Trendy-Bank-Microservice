-- The transfer from entry to posting, reject and reversal, with all accounting.
DECLARE
    L_REF VARCHAR2(30);
    L     VARCHAR2(4000);
    N     NUMBER;
    G0    NUMBER;
@@lib.sql

    FUNCTION GL_CLOSING(P_CCY IN VARCHAR2) RETURN NUMBER IS
        L_SUM NUMBER;
    BEGIN
        SELECT NVL(SUM(CLOSING_BALANCE), 0) INTO L_SUM FROM GLTB_ACCOUNT_BALANCE WHERE CURRENCY_CODE = P_CCY;
        RETURN L_SUM;
    END GL_CLOSING;

    PROCEDURE CHECK_LEDGER(P_TEST IN VARCHAR2, P_REF IN VARCHAR2, P_ENTRIES IN VARCHAR2) IS
    BEGIN
        SELECT LISTAGG(EVENT || ' ' || DRCR_IND || ' ' || AC_NO || ' ' || FCY_AMOUNT || ' ' || TRN_CODE || ' ' || AMOUNT_TAG, '; ')
                   WITHIN GROUP (ORDER BY EVENT_SR_NO, ENTRY_SEQ_NO)
          INTO L FROM ACTB_DAILY_LOG WHERE TRN_REF_NO = P_REF;
        EQ(P_TEST || ' daily log', L, P_ENTRIES);
        SELECT NVL(SUM(CASE DR_CR WHEN 'D' THEN FCY_AMOUNT ELSE -FCY_AMOUNT END), 0)
             + NVL(SUM(CASE DR_CR WHEN 'D' THEN LCY_AMOUNT ELSE -LCY_AMOUNT END), 0)
          INTO N FROM GLTB_JOURNAL_DETAIL WHERE REFERENCE_NO = P_REF;
        EQ(P_TEST || ' GL debit = credit', N, 0);
    END CHECK_LEDGER;
BEGIN
    FOR R IN (SELECT 'KHR' CCY, 'IFTK' PRODUCT FROM DUAL UNION ALL SELECT 'USD', 'IFTU' FROM DUAL) LOOP
        SAVEPOINT ONE_CCY;
        NEW_ACCOUNT(C_A, R.CCY); NEW_ACCOUNT(C_B, R.CCY);
        G0 := GL_CLOSING(R.CCY);

        ENTER('T1', 250.5, R.CCY); L_REF := G_REF;
        EQ(R.CCY || ' enter', G_CODE, NULL);
        EQ(R.CCY || ' reference', REGEXP_SUBSTR(L_REF, '^FT\d{14}$'), L_REF);
        EQ(R.CCY || ' captured', CONTRACT_STATE(L_REF), 'CAPTURED/U/U/PENDING');
        EQ(R.CCY || ' hold on A', ACCOUNT_STATE(C_A), '1000/250.5/0');
        EQ(R.CCY || ' hold on B', ACCOUNT_STATE(C_B), '1000/0/250.5');
        SELECT PRODUCT || '/' || DECISION || '/' || K.MAKER_ID INTO L
          FROM FTTB_CONTRACT_MASTER M JOIN FTTB_CONTRACT_MCK K ON K.CONTRACT_REF_NO = M.CONTRACT_REF_NO
         WHERE M.CONTRACT_REF_NO = L_REF;
        EQ(R.CCY || ' product and approval row', L, R.PRODUCT || '/PENDING/' || C_MAKER);
        CHECK_LEDGER(R.CCY || ' before approval', L_REF, NULL);

        AUTHORIZE(L_REF);
        EQ(R.CCY || ' authorize', G_CODE, NULL);
        EQ(R.CCY || ' processed', CONTRACT_STATE(L_REF), 'PROCESSED/A/P/SETTLED');
        EQ(R.CCY || ' A paid', ACCOUNT_STATE(C_A), '749.5/0/0');
        EQ(R.CCY || ' B received', ACCOUNT_STATE(C_B), '1250.5/0/0');
        EQ(R.CCY || ' events', EVENTS(L_REF), 'SAVE,AUTH,INIT,LIQD');
        CHECK_LEDGER(R.CCY || ' posted', L_REF,
            'LIQD D ' || C_A || ' 250.5 FTR TRANSFER; LIQD C ' || C_B || ' 250.5 FTR TRANSFER');
        EQ(R.CCY || ' total GL unchanged', GL_CLOSING(R.CCY) - G0, 0);
        SELECT LISTAGG(ADVICE_TYPE || ' ' || ADVICE_STATUS, ',') WITHIN GROUP (ORDER BY ADVICE_TYPE DESC)
          INTO L FROM FTTB_ADVICE WHERE CONTRACT_REF_NO = L_REF;
        EQ(R.CCY || ' advices', L, 'DEBIT PENDING,CREDIT PENDING');
        SELECT ACY_TODAY_TOVER_DR || '/' || ACY_TODAY_TOVER_CR INTO L FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = C_A;
        EQ(R.CCY || ' turnover of A', L, '250.5/0');

        AUTHORIZE(L_REF);            EQ(R.CCY || ' authorize twice', G_CODE, 'FT-024');
        REJECT(L_REF);               EQ(R.CCY || ' reject after posting', G_CODE, 'FT-024');

        REVERSE_(L_REF);
        EQ(R.CCY || ' reverse', G_CODE, NULL);
        EQ(R.CCY || ' reversed', CONTRACT_STATE(L_REF), 'REVERSED/A/R/REVERSED');
        EQ(R.CCY || ' A has it back', ACCOUNT_STATE(C_A), '1000/0/0');
        EQ(R.CCY || ' B gave it back', ACCOUNT_STATE(C_B), '1000/0/0');
        CHECK_LEDGER(R.CCY || ' reversed', L_REF,
            'LIQD D ' || C_A || ' 250.5 FTR TRANSFER; LIQD C ' || C_B || ' 250.5 FTR TRANSFER; '
            || 'REVR D ' || C_B || ' 250.5 REV TRANSFER; REVR C ' || C_A || ' 250.5 REV TRANSFER');
        REVERSE_(L_REF);             EQ(R.CCY || ' reverse twice', G_CODE, 'FT-030');
        ROLLBACK TO ONE_CCY;
    END LOOP;

    -- Reject
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    ENTER('T2', 300); L_REF := G_REF;
    REVERSE_(L_REF);                 EQ('reverse before posting', G_CODE, 'FT-030');
    REJECT(L_REF, P_REMARKS => ' '); EQ('reject without remarks', G_CODE, 'FT-027');
    REJECT(L_REF, C_MAKER);          EQ('maker rejects', G_CODE, 'FT-025');
    REJECT(L_REF);                   EQ('reject', G_CODE, NULL);
    EQ('rejected', CONTRACT_STATE(L_REF), 'REJECTED/R/C/CANCELLED');
    EQ('hold on A released', ACCOUNT_STATE(C_A), '1000/0/0');
    EQ('hold on B released', ACCOUNT_STATE(C_B), '1000/0/0');
    EQ('reject events', EVENTS(L_REF), 'SAVE,CANC');
    AUTHORIZE(L_REF);                EQ('authorize after reject', G_CODE, 'FT-024');

    -- Reversal when B has spent the money
    ENTER('T3', 500); L_REF := G_REF; AUTHORIZE(L_REF);
    UPDATE STTM_CUST_ACCOUNT SET ACY_AVL_BAL = 499, ACY_CURR_BALANCE = 499 WHERE CUST_AC_NO = C_B;
    REVERSE_(L_REF);                 EQ('reverse without money', G_CODE, 'FT-031');
    EQ('nothing changed', ACCOUNT_STATE(C_B), '499/0/0');
    -- KNOWN BUG, fixed in step 08: money that B holds for another transfer can be taken by a reversal.
    UPDATE STTM_CUST_ACCOUNT SET ACY_AVL_BAL = 600, ACY_CURR_BALANCE = 600, ACY_UNAUTH_DR = 400 WHERE CUST_AC_NO = C_B;
    REVERSE_(L_REF);                 EQ('KNOWN BUG reverse takes held money', G_CODE, NULL);

    FINISH('ft_flow_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
