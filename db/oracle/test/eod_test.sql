-- End of day and beginning of day. Everything is rolled back, so the real branches stay where they are. It
-- locks the business dates while it runs.
DECLARE
    L_REF   VARCHAR2(30);
    L_BACK  VARCHAR2(30);
    L_CODE  VARCHAR2(4000);
    L_TEXT  VARCHAR2(4000);
    L_STAGE VARCHAR2(20);
    L       VARCHAR2(4000);
    N       NUMBER;
    L_FRI   DATE := DATE '2026-11-06';   -- The next working day is Tuesday the 10th
@@lib.sql

    PROCEDURE RUN_(P_BRANCH IN VARCHAR2 DEFAULT NULL, P_USER IN VARCHAR2 DEFAULT 'LABCHECKER') IS
    BEGIN
        AEPKS_BRANCH_EOD.PR_RUN(P_USER, P_BRANCH, L_CODE, L_TEXT);
    END RUN_;

    PROCEDURE NEXT_ IS
    BEGIN
        AEPKS_BRANCH_EOD.PR_NEXT_STAGE(C_CHECKER, '001', L_STAGE, L_CODE, L_TEXT);
    END NEXT_;

    FUNCTION DAYS RETURN VARCHAR2 IS
    BEGIN
        SELECT LISTAGG(D.BRANCH_CODE || ' ' || TO_CHAR(D.TODAY, 'MM-DD') || ' ' || NVL(B.END_OF_INPUT, 'N'), ',') WITHIN GROUP (ORDER BY D.BRANCH_CODE)
          INTO L FROM STTM_DATES D JOIN STTM_BRANCH B ON B.BRANCH_CODE = D.BRANCH_CODE;
        RETURN L;
    END DAYS;
BEGIN
    SAVEPOINT START_;
    -- Without the real transfers that may be waiting
    UPDATE FTTB_CONTRACT_MASTER SET BRANCH_CODE = 'XXX';
    UPDATE STTM_DATES SET TODAY = L_FRI;
    UPDATE STTM_BRANCH SET END_OF_INPUT = NULL;
    UPDATE FTTM_PRODUCT_PREF SET FUTURE_VALUE_DAYS = 30 WHERE PRODUCT_CODE = 'IFTK';
    ALLOW_BRANCH('002'); ALLOW_BRANCH('003');
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B); NEW_ACCOUNT('TEST-FT-002', P_BRANCH => '002');

    RUN_('001', 'NOBODY');                    EQ('unknown user', L_CODE, 'EOD-001');
    RUN_('999');                              EQ('unknown branch', L_CODE, 'EOD-002');

    -- A day with a posted, a future, a held and a waiting transfer, and a requested reversal
    ENTER('P1', 100); L_BACK := G_REF; AUTHORIZE(L_BACK);
    ENTER('F1', 50, P_CR => 'TEST-FT-002', P_CR_BRN => '002', P_VALUE_DATE => L_FRI + 4); L_REF := G_REF; AUTHORIZE(L_REF);
    ENTER('H1', NULL, P_HOLD => 'Y');
    ENTER('W1', 30);
    RUN_;                                     EQ('a transfer waits', L_CODE, 'EOD-004');
    EQ('text', L_TEXT, 'Branch 001, stage EOTI: 1 transfers and 0 reversals wait for a checker. Authorize, reject or delete them first.');
    EQ('still open', DAYS, '001 11-06 N,002 11-06 N,003 11-06 N');
    REJECT(G_REF);
    GWPKS_FTSERVICE.PR_REQUEST_REVERSAL(L_BACK, C_MAKER, 'Mistake', 'N', G_CODE, G_TEXT);
    RUN_;                                     EQ('a reversal waits', L_CODE, 'EOD-004');
    GWPKS_FTSERVICE.PR_REJECT_REVERSAL(L_BACK, C_CHECKER, 'No', G_CODE, G_TEXT);
    UPDATE ACTB_DAILY_LOG SET LCY_AMOUNT = LCY_AMOUNT + 1 WHERE TRN_REF_NO = L_BACK AND DRCR_IND = 'D';
    RUN_;                                     EQ('debit and credit differ', L_CODE, 'EOD-005');
    UPDATE ACTB_DAILY_LOG SET LCY_AMOUNT = LCY_AMOUNT - 1 WHERE TRN_REF_NO = L_BACK AND DRCR_IND = 'D';

    -- Step by step
    NEXT_;                                    EQ('EOTI', L_STAGE || L_CODE, 'EOTI');
    ENTER('T1', 1);                           EQ('no input after EOTI', G_CODE, 'FT-040');
    ENTER('T1', 1, P_HOLD => 'Y');            EQ('no hold after EOTI', G_CODE, 'FT-040');
    NEXT_;                                    EQ('EOFI', L_STAGE || L_CODE, 'EOFI');
    REVERSE_(L_BACK);                         EQ('no entries after EOFI', G_CODE, 'FT-040');
    NEXT_;                                    EQ('EOD', L_STAGE || L_CODE, 'EOD');
    SELECT COUNT(*) INTO N FROM MSTB_DLY_MSG_OUT WHERE REFERENCE_NO = L_BACK;      EQ('advices written', N, 2);
    SELECT ACY_TODAY_TOVER_DR INTO N FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = C_A; EQ('turnover starts at 0', N, 0);
    EQ('001 is ahead', DAYS, '001 11-06 E,002 11-06 N,003 11-06 N');

    -- All together: 001 waits for the others, then Autobook posts to 002
    RUN_;                                     EQ('run to the end', L_CODE || L_TEXT, NULL);
    EQ('next working day, open', DAYS, '001 11-10 N,002 11-10 N,003 11-10 N');
    EQ('Autobook posted', CONTRACT_STATE(L_REF), 'PROCESSED/A/P/SETTLED');
    EQ('002 has the money', ACCOUNT_STATE('TEST-FT-002'), '1050/0/0');
    SELECT TO_CHAR(PREV_WORKING_DAY, 'MM-DD') || ' ' || TO_CHAR(NEXT_WORKING_DAY, 'MM-DD') INTO L FROM STTM_DATES WHERE BRANCH_CODE = '001';
    EQ('previous and next day', L, '11-06 11-11');
    SELECT COUNT(*) INTO N FROM ACTB_HISTORY WHERE TRN_REF_NO = L_BACK; EQ('closed day archived', N, 2);
    SELECT COUNT(*) INTO N FROM ACTB_HISTORY WHERE TRN_REF_NO = L_REF;  EQ('new day not archived', N, 0);
    SELECT LISTAGG(EOC_STAGE || ' ' || EOC_STAGE_STATUS || RETRY_SEQ_NO, ',') WITHIN GROUP (ORDER BY EOC_STAGE_SEQ) INTO L
      FROM AETB_EOC_RUNCHART_HISTORY WHERE EOC_REF_NO = 'EOD20261106001';
    EQ('run chart', L, 'EOTI C4,EOFI C1,EOD C1,DATE C1,BOD C1,EOPD C1,TI C1');
    SELECT ERROR_PARAM INTO L FROM AETB_EOC_PROGRAMS_HISTORY WHERE EOC_REF_NO = 'EOD20261106001' AND EOC_BATCH = 'FT_AUTOBOOK';
    EQ('Autobook result', L, '1 posted, 0 still waiting');
    SELECT COUNT(*) INTO N FROM AETB_EOC_MASTER; EQ('no run is open', N, 0);
    ENTER('N1', 1);                           EQ('input is open again', G_CODE, NULL);
    EQ('with the new date', SUBSTR(G_REF, 1, 8), 'FT261110');

    -- A day that has not come
    REJECT(G_REF);
    UPDATE STTM_DATES SET TODAY = TRUNC(SYSDATE) + 1;
    RUN_;                                     EQ('tomorrow', L_CODE, 'EOD-003');

    FINISH('eod_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
