-- Long Khmer text and amounts with too many decimals. One Khmer letter takes 3 bytes, so the lengths must count characters.
DECLARE
    L_REF VARCHAR2(30);
    N     NUMBER;
    L_255 VARCHAR2(4000);
    L_500 VARCHAR2(4000);
    L_NAME VARCHAR2(255);
@@lib.sql

    FUNCTION FN_KHMER(P_LENGTH IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN REPLACE(RPAD('x', P_LENGTH, 'x'), 'x', TO_CHAR(UNISTR('\1780')));
    END FN_KHMER;

    PROCEDURE ENTER_TEXT(P_SOURCE IN VARCHAR2, P_NARRATIVE IN VARCHAR2) IS
    BEGIN
        GWPKS_FTSERVICE.PR_NEW(P_SOURCE, '001', C_A, '001', C_B, 'KHR', 100, NULL, P_NARRATIVE, C_MAKER, G_REF, G_CODE, G_TEXT);
    END ENTER_TEXT;
BEGIN
    L_255 := FN_KHMER(255); L_500 := FN_KHMER(500); L_NAME := FN_KHMER(85);
    EQ('test text has 3 bytes per letter', LENGTHB(L_255), 765);
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    -- The longest name that a customer can have
    UPDATE STTM_CUSTOMER SET FULL_NAME = L_NAME
     WHERE CUSTOMER_NO IN (SELECT CUST_NO FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = C_A);

    ENTER_TEXT('KH1', L_255); L_REF := G_REF;        EQ('enter 255 Khmer letters', G_CODE, NULL);
    SELECT COUNT(*) INTO N FROM FTTB_CONTRACT_MASTER M
      JOIN FTTB_CONTRACT_DETAILS D ON D.CONTRACT_REF_NO = M.CONTRACT_REF_NO
      JOIN CSTB_CONTRACT C ON C.CONTRACT_REF_NO = M.CONTRACT_REF_NO
     WHERE M.CONTRACT_REF_NO = L_REF AND M.NARRATIVE = L_255 AND D.NARRATIVE = L_255 AND C.REMARKS = L_255;
    EQ('saved complete in every table', N, 1);
    SELECT COUNT(*) INTO N FROM FTTB_CONTRACT_PARTY WHERE CONTRACT_REF_NO = L_REF AND LENGTH(PARTY_NAME) = 85;
    EQ('names of both parties complete', N, 2);
    GWPKS_FTSERVICE.PR_REJECT(L_REF, C_CHECKER, L_500, G_CODE, G_TEXT);
    EQ('reject with 500 Khmer letters', G_CODE, NULL);
    SELECT MAX(LENGTH(CHECKER_REMARKS)) INTO N FROM VW_FT_CONTRACT WHERE CONTRACT_REF_NO = L_REF;
    EQ('remarks complete', N, 500);
    GWPKS_FTSERVICE.PR_AMEND(L_REF, '001', C_A, '001', C_B, 'KHR', 100, NULL, L_255, C_MAKER, G_CODE, G_TEXT);
    EQ('correct it', G_CODE, NULL);
    SELECT MAX(LENGTH(NARRATIVE)) INTO N FROM FTTB_CONTRACT_VERSION WHERE CONTRACT_REF_NO = L_REF;
    EQ('old version complete', N, 255);
    AUTHORIZE(L_REF);                                EQ('authorize', G_CODE, NULL);
    EQ('posted', CONTRACT_STATE(L_REF), 'PROCESSED/A/P/SETTLED');
    SELECT COUNT(*) INTO N FROM GLTB_JOURNAL_HEADER H JOIN GLTB_JOURNAL_DETAIL D ON D.JOURNAL_NO = H.JOURNAL_NO
     WHERE H.RELATED_REF_NO = L_REF AND H.NARRATIVE = L_255 AND D.LINE_NARRATIVE = L_255;
    EQ('journal text complete', N, 2);
    FTPKS_FTDTRONL_ADVICE.PR_GENERATE('001', N);
    EQ('both advices written', N, 2);

    GWPKS_FTSERVICE.PR_REQUEST_REVERSAL(L_REF, C_MAKER, L_500, 'N', G_CODE, G_TEXT);
    EQ('ask for a reversal with 500 Khmer letters', G_CODE, NULL);
    GWPKS_FTSERVICE.PR_REJECT_REVERSAL(L_REF, C_CHECKER, L_500, G_CODE, G_TEXT);
    EQ('reject it with 500 Khmer letters', G_CODE, NULL);
    GWPKS_FTSERVICE.PR_REQUEST_REVERSAL(L_REF, C_MAKER, L_500, 'N', G_CODE, G_TEXT);
    GWPKS_FTSERVICE.PR_APPROVE_REVERSAL(L_REF, C_CHECKER, G_CODE, G_TEXT);
    EQ('reverse', G_CODE, NULL);
    EQ('A has the money back', ACCOUNT_STATE(C_A), '1000/0/0');

    -- Decimals. KHR and USD have 2, JPY has none.
    ENTER('DEC', 1.001);                             EQ('3 decimals', G_CODE, 'FT-002');
    ENTER('DEC', 0.004);                             EQ('less than the smallest amount', G_CODE, 'FT-002');
    ENTER('DEC', 1.0004);                            EQ('4 decimals are not rounded away', G_CODE, 'FT-002');
    ENTER('DEC', 1.001, P_HOLD => 'Y');              EQ('3 decimals on hold', G_CODE, 'FT-002');
    GWPKS_FTSERVICE.PR_NEW_CHANNEL('MOBILE', '000000101', 'DEC', '001', C_A, '001', C_B, 'KHR', 1.001, 'Test', G_REF, G_CODE, G_TEXT);
    EQ('3 decimals from a channel', G_CODE, 'FT-002');
    UPDATE CYTM_CCY_DEFN SET CCY_DECIMALS = 0 WHERE CCY_CODE = 'KHR';
    ENTER('DEC', 1.5);                               EQ('currency without decimals', G_CODE, 'FT-002');
    UPDATE CYTM_CCY_DEFN SET CCY_DECIMALS = 2 WHERE CCY_CODE = 'KHR';
    EQ('nothing held', ACCOUNT_STATE(C_A), '1000/0/0');
    ENTER('DEC', 1.25); L_REF := G_REF;              EQ('2 decimals', G_CODE, NULL);
    GWPKS_FTSERVICE.PR_AMEND(L_REF, '001', C_A, '001', C_B, 'KHR', 1.255, NULL, 'Test', C_MAKER, G_CODE, G_TEXT);
    EQ('correct to 3 decimals', G_CODE, 'FT-002');
    EQ('the first version stays', ACCOUNT_STATE(C_A), '1000/1.25/0');

    FINISH('ft_text_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
