-- What the maker and the checker can do with a transfer: hold, amend, delete, repair after a rejection,
-- confirm warnings, type again, several approvals, user rights, and the log of received requests.
DECLARE
    L_REF  VARCHAR2(30);
    L_REF2 VARCHAR2(30);
    L      VARCHAR2(4000);
    N      NUMBER;
@@lib.sql

    PROCEDURE DELETE_(P_REF IN VARCHAR2, P_USER IN VARCHAR2 DEFAULT 'LABMAKER') IS
    BEGIN
        G_CODE := NULL;
        GWPKS_FTSERVICE.PR_DELETE(P_REF, P_USER, G_CODE, G_TEXT);
    END DELETE_;

    FUNCTION STATUS(P_REF IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT PROCESS_STATUS || ' v' || VERSION_NO || ' ' || RECORD_STAT INTO L
          FROM FTTB_CONTRACT_MASTER WHERE CONTRACT_REF_NO = P_REF;
        RETURN L;
    END STATUS;

    FUNCTION DECISIONS(P_REF IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT LISTAGG('v' || VERSION_NO || '.' || LEVEL_NO || ' ' || DECISION || ' ' || CHECKER_ID, ',')
                   WITHIN GROUP (ORDER BY APPROVAL_NO)
          INTO L FROM FTTB_CONTRACT_MCK WHERE CONTRACT_REF_NO = P_REF;
        RETURN L;
    END DECISIONS;

    FUNCTION WARNINGS(P_REF IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT LISTAGG(ERROR_CODE || ' ' || RESOLVED_FLAG, ',') WITHIN GROUP (ORDER BY SEQ_NO)
          INTO L FROM FBTB_OVD WHERE XREF = P_REF;
        RETURN L;
    END WARNINGS;

    PROCEDURE NEW_ACCOUNTS IS
    BEGIN
        NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B); NEW_ACCOUNT('TEST-FT-C');
    END NEW_ACCOUNTS;
BEGIN
    SAVEPOINT START_;

    -- Hold
    NEW_ACCOUNTS;
    ENTER('H1', NULL, P_CR => NULL, P_CR_BRN => NULL, P_CCY => NULL, P_HOLD => 'Y'); L_REF := G_REF;
    EQ('hold', G_CODE, NULL);
    EQ('hold status', STATUS(L_REF), 'HOLD v1 O');
    EQ('hold takes no money', ACCOUNT_STATE(C_A), '1000/0/0');
    EQ('hold events', EVENTS(L_REF), 'SAVE');
    SELECT COUNT(*) INTO N FROM VW_FT_CONTRACT WHERE CONTRACT_REF_NO = L_REF; EQ('hold is in the view', N, 1);
    SELECT COUNT(*) INTO N FROM CSTB_CONTRACT WHERE CONTRACT_REF_NO = L_REF;  EQ('no contract yet', N, 0);
    ENTER('H1', NULL, P_CR => NULL, P_CR_BRN => NULL, P_CCY => NULL, P_HOLD => 'Y');
    EQ('hold again is a retry', G_REF, L_REF);
    AUTHORIZE(L_REF);                 EQ('hold is not authorized', G_CODE, 'FT-024');
    REJECT(L_REF);                    EQ('hold is not rejected', G_CODE, 'FT-024');
    AMEND(L_REF, 100, P_CR => NULL);  EQ('complete it with a missing field', G_CODE, 'FT-001');
    AMEND(L_REF, 100);                EQ('complete it', G_CODE, NULL);
    EQ('completed', STATUS(L_REF), 'CAPTURED v2 O');
    EQ('now the money is held', ACCOUNT_STATE(C_A), '1000/100/0');
    AUTHORIZE(L_REF);                 EQ('authorize', G_CODE, NULL);
    EQ('posted', CONTRACT_STATE(L_REF), 'PROCESSED/A/P/SETTLED');
    EQ('events', EVENTS(L_REF), 'SAVE,AMND,AUTH,INIT,LIQD');
    EQ('approval', DECISIONS(L_REF), 'v2.1 APPROVED LABCHECKER');
    ENTER('H2', -1, P_HOLD => 'Y');           EQ('hold with a wrong amount', G_CODE, 'FT-002');
    ENTER('H2', 1, P_CR => 'NONE', P_HOLD => 'Y'); EQ('hold with an unknown account', G_CODE, 'FT-ACC-006');
    ENTER('H2', 99999999, P_HOLD => 'Y'); L_REF := G_REF; EQ('hold above all limits', G_CODE, NULL);
    DELETE_(L_REF);                   EQ('delete a hold', G_CODE, NULL);
    EQ('deleted hold', STATUS(L_REF), 'CANCELLED v1 C');
    ROLLBACK TO START_;

    -- Amend
    NEW_ACCOUNTS;
    ENTER('A1', 300); L_REF := G_REF;
    AMEND(L_REF, 200, P_USER => C_CHECKER);   EQ('another user amends', G_CODE, 'FT-044');
    AMEND(L_REF, 900.01);                     EQ('amend above the balance', G_CODE, 'FT-022');
    EQ('nothing changed', STATUS(L_REF) || ' ' || ACCOUNT_STATE(C_A), 'CAPTURED v1 O 1000/300/0');
    AMEND(L_REF, 900, P_CR => 'TEST-FT-C');   EQ('amend uses its own money again', G_CODE, NULL);
    EQ('amended', STATUS(L_REF), 'CAPTURED v2 O');
    EQ('hold on A moved', ACCOUNT_STATE(C_A), '1000/900/0');
    EQ('hold on B released', ACCOUNT_STATE(C_B), '1000/0/0');
    EQ('hold on C', ACCOUNT_STATE('TEST-FT-C'), '1000/0/900');
    SELECT MAX(VERSION_NO || ' ' || DR_AMOUNT || ' ' || CR_ACCOUNT || ' ' || NARRATIVE) INTO L
      FROM FTTB_CONTRACT_VERSION WHERE CONTRACT_REF_NO = L_REF;
    EQ('old version kept', L, '1 300 ' || C_B || ' Test');
    SELECT D.CONTRACT_AMOUNT || ' ' || D.CREDIT_ACCOUNT || ' ' || C.CONTRACT_AMOUNT || ' ' || C.LATEST_VERSION_NO INTO L
      FROM FTTB_CONTRACT_DETAILS D JOIN CSTB_CONTRACT C ON C.CONTRACT_REF_NO = D.CONTRACT_REF_NO WHERE D.CONTRACT_REF_NO = L_REF;
    EQ('all tables changed', L, '900 TEST-FT-C 900 2');
    AUTHORIZE(L_REF);                         EQ('authorize the new version', G_CODE, NULL);
    EQ('C has the money', ACCOUNT_STATE('TEST-FT-C'), '1900/0/0');
    AMEND(L_REF, 1);                          EQ('amend after posting', G_CODE, 'FT-043');
    DELETE_(L_REF);                           EQ('delete after posting', G_CODE, 'FT-043');
    ROLLBACK TO START_;

    -- Rejected, repaired, deleted
    NEW_ACCOUNTS;
    ENTER('R1', 300); L_REF := G_REF;
    REJECT(L_REF, P_REMARKS => 'Wrong amount');
    EQ('rejected stays open', STATUS(L_REF), 'REJECTED v1 O');
    SELECT CHECKER_REMARKS INTO L FROM VW_FT_CONTRACT WHERE CONTRACT_REF_NO = L_REF; EQ('maker sees why', L, 'Wrong amount');
    AUTHORIZE(L_REF);                         EQ('authorize a rejected one', G_CODE, 'FT-024');
    AMEND(L_REF, 200);                        EQ('repair', G_CODE, NULL);
    SELECT CHECKER_REMARKS INTO L FROM VW_FT_CONTRACT WHERE CONTRACT_REF_NO = L_REF; EQ('new version has no remarks', L, NULL);
    AUTHORIZE(L_REF);                         EQ('authorize the repaired one', G_CODE, NULL);
    EQ('repaired amount', ACCOUNT_STATE(C_A), '800/0/0');
    EQ('decisions', DECISIONS(L_REF), 'v1.1 REJECTED LABCHECKER,v2.1 APPROVED LABCHECKER');
    ENTER('R2', 100); L_REF := G_REF;
    DELETE_(L_REF, C_CHECKER);                EQ('another user deletes', G_CODE, 'FT-044');
    DELETE_(L_REF);                           EQ('delete', G_CODE, NULL);
    EQ('deleted', CONTRACT_STATE(L_REF), 'CANCELLED/U/C/CANCELLED');
    EQ('hold released', ACCOUNT_STATE(C_A), '800/0/0');
    EQ('delete events', EVENTS(L_REF), 'SAVE,CANC');
    DELETE_(L_REF);                           EQ('delete twice', G_CODE, 'FT-043');
    AMEND(L_REF, 1);                          EQ('amend a deleted one', G_CODE, 'FT-043');
    ROLLBACK TO START_;

    -- A similar transfer is a warning
    NEW_ACCOUNTS;
    ENTER('S1', 10); ENTER('S2', 10);         EQ('no check at the start', G_CODE, NULL);
    UPDATE FTTM_PRODUCT_PREF SET SIMILAR_DAYS = 2 WHERE PRODUCT_CODE = 'IFTK';
    ENTER('S3', 11);                          EQ('another amount', G_CODE, NULL);
    ENTER('S4', 10, P_CR => 'TEST-FT-C');     EQ('another account', G_CODE, NULL);
    ENTER('S5', 10);                          EQ('similar', G_CODE, 'FT-039');
    EQ('text names it', SUBSTR(G_TEXT, 1, 45), 'Confirm these warnings first: FT-038 Transfer');
    EQ('nothing stored', G_REF, NULL);
    ENTER('S5', 10, P_ACCEPT => 'Y'); L_REF := G_REF; EQ('maker confirms', G_CODE, NULL);
    EQ('open warning', WARNINGS(L_REF), 'FT-038 N');
    AUTHORIZE(L_REF);                         EQ('checker has to confirm too', G_CODE, 'FT-039');
    AUTHORIZE(L_REF, P_ACCEPT => 'Y');        EQ('checker confirms', G_CODE, NULL);
    EQ('warning is settled', WARNINGS(L_REF), 'FT-038 Y');
    ENTER('S6', 10, P_ACCEPT => 'Y'); L_REF := G_REF;
    AMEND(L_REF, 12);                         EQ('amend to a different amount', G_CODE, NULL);
    EQ('warning is gone', WARNINGS(L_REF), NULL);
    UPDATE FTTB_CONTRACT_MASTER SET BOOK_DATE = BOOK_DATE - 3 WHERE DR_ACCOUNT = C_A;
    ENTER('S7', 10);                          EQ('too long ago', G_CODE, NULL);
    ROLLBACK TO START_;

    -- The bank decides how serious a limit is
    NEW_ACCOUNT(C_A, P_BALANCE => 90000000); NEW_ACCOUNT(C_B);
    UPDATE FTTM_LIMIT SET MAX_AMOUNT = 50 WHERE PRODUCT_CODE = 'IFTK' AND CURRENCY_CODE = 'KHR';
    ENTER('M1', 51, P_ACCEPT => 'Y');         EQ('error cannot be confirmed', G_CODE, 'FT-015');
    UPDATE FTTM_MESSAGE SET MESSAGE_TYPE = 'O' WHERE ERR_CODE = 'FT-015';
    ENTER('M1', 51);                          EQ('override asks', G_CODE, 'FT-039');
    ENTER('M1', 51, P_ACCEPT => 'Y');         EQ('override confirmed', G_CODE, NULL);
    UPDATE FTTM_MESSAGE SET MESSAGE_TYPE = 'I' WHERE ERR_CODE = 'FT-015';
    ENTER('M2', 51);                          EQ('ignored', G_CODE, NULL);
    EQ('no warning', WARNINGS(G_REF), NULL);
    ROLLBACK TO START_;

    -- Re-key
    NEW_ACCOUNTS;
    UPDATE FTTM_PRODUCT_PREF SET REKEY_FIELDS = 'AMOUNT,CR_ACCOUNT' WHERE PRODUCT_CODE = 'IFTK';
    ENTER('K1', 100); L_REF := G_REF;
    AUTHORIZE(L_REF);                                        EQ('nothing typed', G_CODE, 'FT-042');
    AUTHORIZE(L_REF, P_AMOUNT => 1000, P_CR => C_B);         EQ('wrong amount', G_CODE, 'FT-042');
    AUTHORIZE(L_REF, P_AMOUNT => 100, P_CR => 'TEST-FT-C');  EQ('wrong account', G_CODE, 'FT-042');
    AUTHORIZE(L_REF, P_AMOUNT => 100, P_CR => C_B);          EQ('typed again', G_CODE, NULL);
    ROLLBACK TO START_;

    -- Two approvals from 100 on
    NEW_ACCOUNTS; NEW_CHECKER('TESTCHECKER2');
    INSERT INTO FTTM_APPROVAL_LEVEL(PRODUCT_CODE, CURRENCY_CODE, FROM_AMOUNT, LEVELS, AUTH_STAT) VALUES('IFTK', 'KHR', 100, 2, 'A');
    ENTER('L1', 99); AUTHORIZE(G_REF);        EQ('small amount', STATUS(G_REF), 'PROCESSED v1 O');
    ENTER('L2', 100); L_REF := G_REF;
    AUTHORIZE(L_REF);                         EQ('first approval', G_CODE, NULL);
    EQ('still waiting', STATUS(L_REF), 'CAPTURED v1 O');
    SELECT APPROVALS_DONE || '/' || APPROVALS_REQUIRED INTO L FROM VW_FT_CONTRACT WHERE CONTRACT_REF_NO = L_REF;
    EQ('approvals in the view', L, '1/2');
    AUTHORIZE(L_REF);                         EQ('same checker again', G_CODE, 'FT-046');
    AUTHORIZE(L_REF, C_MAKER);                EQ('maker as second checker', G_CODE, 'FT-025');
    AMEND(L_REF, 110);                        EQ('amend after the first approval', G_CODE, NULL);
    AUTHORIZE(L_REF);                         EQ('new version starts again', G_CODE, NULL);
    EQ('one of two', STATUS(L_REF), 'CAPTURED v2 O');
    AUTHORIZE(L_REF, 'TESTCHECKER2');         EQ('second approval', G_CODE, NULL);
    EQ('posted after two', STATUS(L_REF), 'PROCESSED v2 O');
    EQ('levels', DECISIONS(L_REF),
       'v1.1 APPROVED LABCHECKER,v2.1 APPROVED LABCHECKER,v2.2 APPROVED TESTCHECKER2');
    EQ('level events', EVENTS(L_REF), 'SAVE,APPR,AMND,APPR,AUTH,INIT,LIQD');
    ENTER('L3', 200); L_REF := G_REF; AUTHORIZE(L_REF); REJECT(L_REF, 'TESTCHECKER2');
    EQ('second checker rejects', STATUS(L_REF), 'REJECTED v1 O');
    ROLLBACK TO START_;

    -- User rights. The limits of the test users are 5,000 to enter and 10,000 to authorize, in USD.
    NEW_ACCOUNT(C_A, 'USD', 90000); NEW_ACCOUNT(C_B, 'USD');
    UPDATE FTTM_LIMIT SET MAX_AMOUNT = 80000, DAILY_LIMIT = NULL WHERE PRODUCT_CODE = 'IFTU' AND CURRENCY_CODE = 'USD';
    ENTER('U1', 5000.01, 'USD');              EQ('above the limit of the maker', G_CODE, 'FT-037');
    ENTER('U1', 5000, 'USD'); L_REF := G_REF; EQ('the limit of the maker', G_CODE, NULL);
    UPDATE SMTB_USER SET MAX_AUTH_AMT = 4999.99 WHERE USER_ID = C_CHECKER;
    AUTHORIZE(L_REF);                         EQ('above the limit of the checker', G_CODE, 'FT-037');
    REJECT(L_REF);                            EQ('reject needs no limit', G_CODE, NULL);
    DELETE FROM SMTB_USER_PRODUCTS WHERE USER_ID = C_MAKER AND PRODUCT_CODE = 'IFTU';
    ENTER('U2', 1, 'USD');                    EQ('product not allowed', G_CODE, 'FT-036');
    UPDATE SMTB_USER SET PRODUCTS_ALLOWED = 'N' WHERE USER_ID = C_MAKER;
    ENTER('U2', 1, 'USD');                    EQ('list of products that are not allowed', G_CODE, NULL);
    DELETE FROM SMTB_USER_BRANCHES WHERE USER_ID IN (C_MAKER, C_CHECKER) AND BRANCH = '001';
    AUTHORIZE(G_REF);                         EQ('checker of another branch', G_CODE, 'FT-035');
    ENTER('U3', 1, 'USD');                    EQ('maker of another branch', G_CODE, 'FT-035');
    ENTER('U3', NULL, 'USD', P_HOLD => 'Y');  EQ('hold in another branch', G_CODE, 'FT-035');
    ROLLBACK TO START_;
    NEW_ACCOUNT(C_A, 'KHR', 90000000); NEW_ACCOUNT(C_B);
    UPDATE FTTM_LIMIT SET MAX_AMOUNT = 80000000, DAILY_LIMIT = NULL WHERE PRODUCT_CODE = 'IFTK' AND CURRENCY_CODE = 'KHR';
    N := 5000 * FTPKS_FTDTRONL_UTILS.FN_LCY_RATE('001', 'USD');
    ENTER('U4', N + 1);                       EQ('limit in the other currency', G_CODE, 'FT-037');
    ENTER('U4', N);                           EQ('exactly the limit', G_CODE, NULL);
    ROLLBACK TO START_;

    -- Log of received requests. It survives the rollback of the transfer.
    NEW_ACCOUNTS;
    ENTER('LOG1', 10); L_REF := G_REF;
    SELECT MAX(PROCESS_STATUS || ' ' || EXT_SYSTEM || ' ' || TO_CHAR(RESPONSE_PAYLOAD)) INTO L FROM GWTB_MSG_IN_LOG
     WHERE MSG_ID = 'LOG1' AND REQUEST_PAYLOAD LIKE '%TEST-FT-%';
    EQ('request logged', L, 'S FT_INTERNAL ' || L_REF);
    ENTER('LOG2', 9999999);
    SELECT MAX(PROCESS_STATUS || ' ' || ERROR_CODE || ' ' || JSON_VALUE(REQUEST_PAYLOAD, '$.amount')) INTO L FROM GWTB_MSG_IN_LOG
     WHERE MSG_ID = 'LOG2' AND REQUEST_PAYLOAD LIKE '%TEST-FT-%';
    EQ('failed request logged', L, 'E ' || G_CODE || ' 9999999');
    ROLLBACK TO START_;
    SELECT MAX(PROCESS_STATUS) INTO L FROM GWTB_MSG_IN_LOG WHERE MSG_ID = 'LOG1' AND REQUEST_PAYLOAD LIKE '%TEST-FT-%';
    EQ('unprocessed after a rollback', L, 'N');

    FINISH('ft_maker_checker_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
