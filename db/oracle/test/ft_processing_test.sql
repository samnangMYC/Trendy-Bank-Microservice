-- What happens after the approval: value dates, Autobook, no money, accounting and advices from the setup
-- of the product, and reversal with a maker and a checker.
DECLARE
    L_REF   VARCHAR2(30);
    L_OTHER VARCHAR2(30);
    L       VARCHAR2(4000);
    N       NUMBER;
    N2      NUMBER;
    L_FRI   DATE := DATE '2026-11-06';   -- A Friday; Monday 9 November is a holiday in the calendar of 2026
@@lib.sql

    FUNCTION STATUS(P_REF IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT PROCESS_STATUS || ' ' || TO_CHAR(VALUE_DATE, 'MM-DD') INTO L FROM FTTB_CONTRACT_MASTER WHERE CONTRACT_REF_NO = P_REF;
        RETURN L;
    END STATUS;

    PROCEDURE SET_TODAY(P_DATE IN DATE) IS
    BEGIN
        UPDATE STTM_DATES SET TODAY = P_DATE;
    END SET_TODAY;

    FUNCTION VD_BALANCES(P_NO IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT LISTAGG(TO_CHAR(VAL_DT, 'MM-DD') || ' ' || BAL, ',') WITHIN GROUP (ORDER BY VAL_DT)
          INTO L FROM ACTB_VD_BAL WHERE ACC = P_NO;
        RETURN L;
    END VD_BALANCES;

    PROCEDURE ASK_REVERSAL(P_REF IN VARCHAR2, P_USER IN VARCHAR2 DEFAULT 'LABMAKER', P_REASON IN VARCHAR2 DEFAULT 'Mistake',
                           P_KEEP IN VARCHAR2 DEFAULT 'N') IS
    BEGIN
        G_CODE := NULL;
        GWPKS_FTSERVICE.PR_REQUEST_REVERSAL(P_REF, P_USER, P_REASON, P_KEEP, G_CODE, G_TEXT);
    END ASK_REVERSAL;

    PROCEDURE APPROVE_REVERSAL(P_REF IN VARCHAR2, P_USER IN VARCHAR2 DEFAULT 'LABCHECKER') IS
    BEGIN
        G_CODE := NULL;
        GWPKS_FTSERVICE.PR_APPROVE_REVERSAL(P_REF, P_USER, G_CODE, G_TEXT);
    END APPROVE_REVERSAL;
BEGIN
    SAVEPOINT START_;

    -- Calendar
    EQ('weekday', CASE WHEN STPKS_BRANCH_DAY.FN_IS_HOLIDAY('001', L_FRI) THEN 'Y' ELSE 'N' END, 'N');
    EQ('Saturday', CASE WHEN STPKS_BRANCH_DAY.FN_IS_HOLIDAY('001', L_FRI + 1) THEN 'Y' ELSE 'N' END, 'Y');
    EQ('next after a weekend and a holiday', TO_CHAR(STPKS_BRANCH_DAY.FN_NEXT_WORKING_DAY('001', L_FRI), 'MM-DD'), '11-10');
    EQ('back over them', TO_CHAR(STPKS_BRANCH_DAY.FN_PREV_WORKING_DAY('001', L_FRI + 4), 'MM-DD'), '11-06');
    EQ('year without a calendar, Sunday', CASE WHEN STPKS_BRANCH_DAY.FN_IS_HOLIDAY('001', DATE '2030-01-06') THEN 'Y' ELSE 'N' END, 'Y');
    EQ('year without a calendar, Monday', CASE WHEN STPKS_BRANCH_DAY.FN_IS_HOLIDAY('001', DATE '2030-01-07') THEN 'Y' ELSE 'N' END, 'N');

    -- The business date counts, not the clock
    SET_TODAY(L_FRI);
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    ENTER('D1', 100); L_REF := G_REF; AUTHORIZE(L_REF);
    EQ('reference has the business date', SUBSTR(L_REF, 1, 8), 'FT261106');
    EQ('value date', STATUS(L_REF), 'PROCESSED 11-06');
    SELECT MIN(TO_CHAR(TRN_DT, 'MM-DD')) || ' ' || MAX(TO_CHAR(VALUE_DT, 'MM-DD')) INTO L FROM ACTB_DAILY_LOG WHERE TRN_REF_NO = L_REF;
    EQ('entry dates', L, '11-06 11-06');
    SELECT MAX(TO_CHAR(JOURNAL_DATE, 'MM-DD')) INTO L FROM GLTB_JOURNAL_HEADER
     WHERE JOURNAL_NO IN (SELECT JOURNAL_NO FROM GLTB_JOURNAL_DETAIL WHERE REFERENCE_NO = L_REF);
    EQ('journal date', L, '11-06');

    -- Back value
    UPDATE FTTM_PRODUCT_PREF SET BACK_VALUE_DAYS = 5 WHERE PRODUCT_CODE = 'IFTK';
    ENTER('B1', 50, P_VALUE_DATE => L_FRI - 2); L_REF := G_REF; EQ('back value', G_CODE, NULL);
    AUTHORIZE(L_REF);                         EQ('post back value', G_CODE, NULL);
    EQ('balance', ACCOUNT_STATE(C_A), '850/0/0');
    EQ('value-dated balances', VD_BALANCES(C_A), '11-04 950,11-06 850');
    EQ('value-dated balances of B', VD_BALANCES(C_B), '11-04 1050,11-06 1150');
    ENTER('B2', 1, P_VALUE_DATE => L_FRI - 7); EQ('too far back', G_CODE, 'FT-023');
    ENTER('B2', 1, P_VALUE_DATE => L_FRI - 5); EQ('a Sunday', G_CODE, 'FT-041');

    -- Future value and holidays
    ENTER('F1', 1, P_VALUE_DATE => L_FRI + 4); EQ('future value is off', G_CODE, 'FT-023');
    UPDATE FTTM_PRODUCT_PREF SET FUTURE_VALUE_DAYS = 30 WHERE PRODUCT_CODE = 'IFTK';
    ENTER('F1', 1, P_VALUE_DATE => L_FRI + 1); EQ('a Saturday', G_CODE, 'FT-041');
    UPDATE FTTM_PRODUCT_PREF SET HOLIDAY_ACTION = 'N' WHERE PRODUCT_CODE = 'IFTK';
    ENTER('F1', 200, P_VALUE_DATE => L_FRI + 1); L_REF := G_REF; EQ('moved', STATUS(L_REF), 'CAPTURED 11-10');
    AUTHORIZE(L_REF);                         EQ('approve', G_CODE, NULL);
    EQ('waits for its date', CONTRACT_STATE(L_REF), 'PENDING_RELEASE/A/A/AUTHORIZED');
    EQ('money is held', ACCOUNT_STATE(C_A), '850/200/0');
    ACPKS_RECON.PR_RUN(L_FRI, C_CHECKER, N, N2);
    SELECT COUNT(*) INTO N2 FROM ACTB_RECON_BREAK WHERE RUN_ID = N AND (REFERENCE IN (C_A, C_B) OR CHECK_CODE IN ('JOURNAL', 'ENTRIES'));
    EQ('reconciliation knows the hold and the entries', N2, 0);
    AUTHORIZE(L_REF);                         EQ('approve twice', G_CODE, 'FT-024');
    AMEND(L_REF, 1);                          EQ('amend after approval', G_CODE, 'FT-043');
    ENTER('F2', 300, P_VALUE_DATE => L_FRI + 4); L_OTHER := G_REF; AUTHORIZE(L_OTHER);
    FTPKS_FTDTRONL_AUTOBOOK.PR_RUN('001', N, N2); EQ('not due', N || '/' || N2, '0/0');
    SET_TODAY(L_FRI + 4);
    UPDATE STTM_CUST_ACCOUNT SET ACY_CURR_BALANCE = 400, ACY_AVL_BAL = 400 WHERE CUST_AC_NO = C_A;
    FTPKS_FTDTRONL_AUTOBOOK.PR_RUN('001', N, N2); EQ('first has no money, like the second', N || '/' || N2, '0/2');
    EQ('money does not cover both holds', STATUS(L_REF), 'FUNDING_EXCEPTION 11-10');
    EQ('still held', ACCOUNT_STATE(C_A), '400/500/0');
    EQ('events', EVENTS(L_REF), 'SAVE,AUTH,FUND');
    AUTHORIZE(L_REF);                         EQ('try again without money', G_CODE, 'FT-022');
    REJECT(L_OTHER);                          EQ('give one up', G_CODE, NULL);
    EQ('approved and then rejected is final', STATUS(L_OTHER), 'CANCELLED 11-10');
    AUTHORIZE(L_REF, C_MAKER);                EQ('maker tries again', G_CODE, 'FT-025');
    SET_TODAY(L_FRI + 5);
    AUTHORIZE(L_REF);                         EQ('try again', G_CODE, NULL);
    EQ('value date is the day of the money', STATUS(L_REF), 'PROCESSED 11-11');
    EQ('no holds left', ACCOUNT_STATE(C_A), '200/0/0');
    ROLLBACK TO START_;

    -- Autobook: one error does not stop the others, and a second run posts nothing twice
    SET_TODAY(L_FRI);
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B); NEW_ACCOUNT('TEST-FT-C');
    UPDATE FTTM_PRODUCT_PREF SET FUTURE_VALUE_DAYS = 30 WHERE PRODUCT_CODE = 'IFTK';
    ENTER('X1', 10, P_VALUE_DATE => L_FRI + 4); L_REF := G_REF;   AUTHORIZE(L_REF);
    ENTER('X2', 20, P_VALUE_DATE => L_FRI + 4, P_CR => 'TEST-FT-C'); L_OTHER := G_REF; AUTHORIZE(L_OTHER);
    UPDATE STTM_CUST_ACCOUNT SET AC_STAT_NO_CR = 'Y' WHERE CUST_AC_NO = C_B;
    SET_TODAY(L_FRI + 4);
    FTPKS_FTDTRONL_AUTOBOOK.PR_RUN('001', N, N2); EQ('one posted', N || '/' || N2, '1/1');
    EQ('failed one waits', STATUS(L_REF), 'PENDING_RELEASE 11-10');
    EQ('the other is posted', STATUS(L_OTHER), 'PROCESSED 11-10');
    SELECT MAX(EVENT_STATUS || ' ' || EVENT_DESCRIPTION) KEEP (DENSE_RANK LAST ORDER BY EVENT_SEQ_NO) INTO L
      FROM FTTB_CONTRACT_EVENT WHERE CONTRACT_REF_NO = L_REF;
    EQ('event tells why', L, 'FAILED FT-ACC-004 Credit is not allowed on the account.');
    UPDATE STTM_CUST_ACCOUNT SET AC_STAT_NO_CR = 'N' WHERE CUST_AC_NO = C_B;
    FTPKS_FTDTRONL_AUTOBOOK.PR_RUN('001', N, N2); EQ('second run', N || '/' || N2, '1/0');
    FTPKS_FTDTRONL_AUTOBOOK.PR_RUN('001', N, N2); EQ('third run', N || '/' || N2, '0/0');
    EQ('each once', ACCOUNT_STATE(C_A), '970/0/0');
    ROLLBACK TO START_;

    -- Accounting from the setup
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    UPDATE FTTM_PRODUCT_ENTRY SET TRN_CODE = 'DEP' WHERE PRODUCT_CODE = 'IFTK' AND PAIR_NO = 1;
    ENTER('S1', 100); L_REF := G_REF; AUTHORIZE(L_REF);
    SELECT LISTAGG(DRCR_IND || ' ' || TRN_CODE, ',') WITHIN GROUP (ORDER BY ENTRY_SEQ_NO) INTO L FROM ACTB_DAILY_LOG WHERE TRN_REF_NO = L_REF;
    EQ('transaction code from the setup', L, 'D DEP,C DEP');
    ENTER('S2', 100); L_REF := G_REF;
    UPDATE FTTM_PRODUCT_ENTRY SET RECORD_STAT = 'C' WHERE PRODUCT_CODE = 'IFTK' AND PAIR_NO = 1 AND DRCR = 'C';
    ENTER('S3', 100);                         EQ('half a pair', G_CODE, 'FT-047');
    AUTHORIZE(L_REF);                         EQ('setup broken since entry', G_CODE, 'FT-999');
    EQ('nothing posted', ACCOUNT_STATE(C_A), '900/100/0');
    ROLLBACK TO START_;

    -- Advices from the setup, with their text
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    ENTER('V1', 1234.5 - 1000); L_REF := G_REF; AUTHORIZE(L_REF);
    SELECT COUNT(*) INTO N FROM FTTB_ADVICE A JOIN FTTB_CONTRACT_MASTER M ON M.CONTRACT_REF_NO = A.CONTRACT_REF_NO
     WHERE A.ADVICE_STATUS = 'PENDING' AND M.BRANCH_CODE = '001';
    FTPKS_FTDTRONL_ADVICE.PR_GENERATE('001', N2); EQ('all pending ones', N2, N);
    FTPKS_FTDTRONL_ADVICE.PR_GENERATE('001', N2); EQ('not twice', N2, 0);
    SELECT LISTAGG(MSG_TYPE || ' ' || CCY || ' ' || AMOUNT || ' ' || CUST_AC_NO, ',') WITHIN GROUP (ORDER BY DCN) INTO L
      FROM MSTB_DLY_MSG_OUT WHERE REFERENCE_NO = L_REF;
    EQ('messages', L, 'DEBIT KHR 234.5 ' || C_A || ',CREDIT KHR 234.5 ' || C_B);
    SELECT MAX(CASE WHEN ADVICE_CONTENT LIKE '%Amount        KHR 234.50%Reference     ' || L_REF || '%' THEN 'Y' END) || MAX(ADVICE_STATUS)
      INTO L FROM FTTB_ADVICE WHERE CONTRACT_REF_NO = L_REF;
    EQ('text', L, 'YGENERATED');
    DELETE FROM FTTM_PRODUCT_ADVICE WHERE PRODUCT_CODE = 'IFTK' AND ADVICE_TYPE = 'CREDIT';
    ENTER('V2', 1); AUTHORIZE(G_REF);
    SELECT LISTAGG(ADVICE_TYPE, ',') INTO L FROM FTTB_ADVICE WHERE CONTRACT_REF_NO = G_REF; EQ('only the debit advice', L, 'DEBIT');
    ROLLBACK TO START_;

    -- Reversal with a maker and a checker
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    ENTER('R1', 100); L_REF := G_REF;
    ASK_REVERSAL(L_REF);                      EQ('not posted yet', G_CODE, 'FT-030');
    AUTHORIZE(L_REF);
    APPROVE_REVERSAL(L_REF);                  EQ('approve without a request', G_CODE, 'FT-045');
    ASK_REVERSAL(L_REF, P_REASON => ' ');     EQ('no reason', G_CODE, 'FT-027');
    ASK_REVERSAL('NONE');                     EQ('unknown transfer', G_CODE, 'FT-019');
    ASK_REVERSAL(L_REF);                      EQ('request', G_CODE, NULL);
    EQ('nothing posted by the request', ACCOUNT_STATE(C_A), '900/0/0');
    ASK_REVERSAL(L_REF);                      EQ('request twice', G_CODE, 'FT-045');
    APPROVE_REVERSAL(L_REF, C_MAKER);         EQ('own request', G_CODE, 'FT-037');
    UPDATE SMTB_USER SET MAX_AUTH_AMT = 100 WHERE USER_ID = C_MAKER;
    APPROVE_REVERSAL(L_REF, C_MAKER);         EQ('own request, with the right to authorize', G_CODE, 'FT-025');
    GWPKS_FTSERVICE.PR_REJECT_REVERSAL(L_REF, C_CHECKER, 'Not now', G_CODE, G_TEXT); EQ('reject the request', G_CODE, NULL);
    SELECT REVERSAL_STATUS INTO L FROM VW_FT_CONTRACT WHERE CONTRACT_REF_NO = L_REF; EQ('status in the view', L, 'REJECTED');
    ASK_REVERSAL(L_REF);                      EQ('ask again', G_CODE, NULL);
    UPDATE STTM_CUST_ACCOUNT SET ACY_CURR_BALANCE = 50, ACY_AVL_BAL = 50 WHERE CUST_AC_NO = C_B;
    APPROVE_REVERSAL(L_REF);                  EQ('B has no money', G_CODE, 'FT-031');
    UPDATE STTM_CUST_ACCOUNT SET ACY_CURR_BALANCE = 1100, ACY_AVL_BAL = 1100 WHERE CUST_AC_NO = C_B;
    APPROVE_REVERSAL(L_REF);                  EQ('approve', G_CODE, NULL);
    EQ('A has it back', ACCOUNT_STATE(C_A), '1000/0/0');
    EQ('B gave it back', ACCOUNT_STATE(C_B), '1000/0/0');
    EQ('reversed', CONTRACT_STATE(L_REF), 'REVERSED/A/R/REVERSED');
    SELECT LISTAGG(ADVICE_TYPE || ' ' || ADVICE_STATUS, ',') WITHIN GROUP (ORDER BY ADVICE_TYPE) INTO L FROM FTTB_ADVICE WHERE CONTRACT_REF_NO = L_REF;
    EQ('no advice for a reversal', L, 'CREDIT CANCELLED,DEBIT CANCELLED');
    ASK_REVERSAL(L_REF);                      EQ('reverse twice', G_CODE, 'FT-030');

    FINISH('ft_processing_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
