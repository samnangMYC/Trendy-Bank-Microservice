-- Transfers from a channel: the owner of the account, limits of the channel, automatic authorization.
DECLARE
    L_REF  VARCHAR2(30);
    L_CUST VARCHAR2(20);
    L      VARCHAR2(4000);
@@lib.sql

    PROCEDURE CHANNEL(P_REF IN VARCHAR2, P_AMOUNT IN NUMBER, P_SOURCE IN VARCHAR2 DEFAULT 'MOBILE',
                      P_CUSTOMER IN VARCHAR2 DEFAULT NULL, P_CCY IN VARCHAR2 DEFAULT 'KHR') IS
    BEGIN
        G_REF := NULL; G_CODE := NULL; G_TEXT := NULL;
        GWPKS_FTSERVICE.PR_NEW_CHANNEL(P_SOURCE, NVL(P_CUSTOMER, L_CUST), P_REF, '001', C_A, '001', C_B,
                                       P_CCY, P_AMOUNT, 'Test', G_REF, G_CODE, G_TEXT);
    END CHANNEL;

    PROCEDURE SET_PREF(P_AUTO IN NUMBER, P_MAX IN NUMBER DEFAULT NULL, P_DAILY IN NUMBER DEFAULT NULL,
                       P_SOURCE IN VARCHAR2 DEFAULT 'MOBILE') IS
    BEGIN
        UPDATE FTTM_SOURCE_PREF SET AUTO_AUTH_LIMIT = P_AUTO, MAX_AMOUNT = P_MAX, DAILY_LIMIT = P_DAILY
         WHERE SOURCE_CODE = P_SOURCE AND PRODUCT_CODE = 'IFTK';
    END SET_PREF;

    FUNCTION WHO(P_REF IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT V.SOURCE_CODE || ' ' || V.MAKER_ID || ' ' || V.CHECKER_ID || ' ' || M.DECISION
          INTO L FROM VW_FT_CONTRACT V JOIN FTTB_CONTRACT_MCK M ON M.CONTRACT_REF_NO = V.CONTRACT_REF_NO
         WHERE V.CONTRACT_REF_NO = P_REF;
        RETURN L;
    END WHO;
BEGIN
    SAVEPOINT START_;
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    SELECT CUST_NO INTO L_CUST FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = C_A;
    SAVEPOINT READY;

    -- As installed, a channel transfer waits for a checker.
    CHANNEL('M1', 100); L_REF := G_REF;
    EQ('enter', G_CODE, NULL);
    EQ('waits for a checker', CONTRACT_STATE(L_REF), 'CAPTURED/U/U/PENDING');
    EQ('the channel is the maker', WHO(L_REF), 'MOBILE MOBILE  PENDING');
    AUTHORIZE(L_REF);
    EQ('a checker authorizes it', G_CODE, NULL);
    EQ('A after posting', ACCOUNT_STATE(C_A), '900/0/0');
    CHANNEL('M2', 10); REJECT(G_REF);
    EQ('a checker rejects it', G_CODE, NULL);
    EQ('reject releases the hold', ACCOUNT_STATE(C_A), '900/0/0');
    ROLLBACK TO READY;

    -- Automatic authorization
    SET_PREF(200);
    CHANNEL('M1', 200); L_REF := G_REF;
    EQ('at the automatic limit', G_CODE, NULL);
    EQ('posted at once', CONTRACT_STATE(L_REF), 'PROCESSED/A/P/SETTLED');
    EQ('SYSTEM is the checker', WHO(L_REF), 'MOBILE MOBILE SYSTEM APPROVED');
    EQ('B has the money', ACCOUNT_STATE(C_B), '1200/0/0');
    EQ('events', EVENTS(L_REF), 'SAVE,AUTH,INIT,LIQD');
    CHANNEL('M1', 200);
    EQ('retry returns the first transfer', G_REF, L_REF);
    EQ('retry does not pay twice', ACCOUNT_STATE(C_A), '800/0/0');
    CHANNEL('M1', 100);           EQ('other amount, same reference', G_CODE, 'FT-017');
    CHANNEL('M2', 200.01);        EQ('above the automatic limit it waits', CONTRACT_STATE(G_REF), 'CAPTURED/U/U/PENDING');
    CHANNEL('M1', 50, 'INTERNET'); EQ('another channel has its own references', G_CODE, NULL);
    EQ('and its own automatic limit', CONTRACT_STATE(G_REF), 'CAPTURED/U/U/PENDING');
    AUTHORIZE(G_REF, 'SYSTEM');   EQ('the automatic checker is not a user', G_CODE, 'FT-026');
    ROLLBACK TO READY;

    -- A refused posting leaves nothing behind.
    SET_PREF(200);
    UPDATE STTM_CUST_ACCOUNT SET AC_STAT_NO_CR = 'Y' WHERE CUST_AC_NO = C_B;
    CHANNEL('M1', 10);
    EQ('credit not allowed', G_CODE, 'FT-ACC-004');
    EQ('no reference', G_REF, NULL);
    EQ('nothing held', ACCOUNT_STATE(C_A), '1000/0/0');
    ROLLBACK TO READY;

    -- A branch transfer always needs a second person.
    SET_PREF(1000, P_SOURCE => 'FT_INTERNAL');
    ENTER('B1', 10);
    EQ('branch transfer waits', CONTRACT_STATE(G_REF), 'CAPTURED/U/U/PENDING');
    EQ('branch source', WHO(G_REF), 'FT_INTERNAL LABMAKER  PENDING');
    ENTER('B2', 10, P_MAKER => 'MOBILE');  EQ('a channel is not a member of staff', G_CODE, 'FT-026');
    ROLLBACK TO READY;

    -- Limits of the channel
    SET_PREF(0, P_MAX => 100, P_DAILY => 150);
    CHANNEL('L1', 100.01);        EQ('above the maximum of the channel', G_CODE, 'FT-015');
    CHANNEL('L2', 100);           EQ('at the maximum of the channel', G_CODE, NULL);
    CHANNEL('L3', 50.01);         EQ('above the daily limit of the channel', G_CODE, 'FT-016');
    CHANNEL('L4', 50);            EQ('at the daily limit of the channel', G_CODE, NULL);
    CHANNEL('L5', 60, 'INTERNET'); EQ('the other channel has its own daily limit', G_CODE, NULL);
    ENTER('L6', 200);             EQ('the branch does not have the limits of the channel', G_CODE, NULL);
    ROLLBACK TO READY;
    UPDATE FTTM_LIMIT SET DAILY_LIMIT = 150 WHERE PRODUCT_CODE = 'IFTK';
    ENTER('P1', 100); CHANNEL('P2', 60);
    EQ('the daily limit of the product counts all sources', G_CODE, 'FT-016');
    ROLLBACK TO READY;

    -- Who and what is refused
    CHANNEL('X1', 1, P_CUSTOMER => 'NOBODY'); EQ('account of another customer', G_CODE, 'FT-ACC-006');
    CHANNEL('X2', 1, 'ATM');         EQ('unknown channel', G_CODE, 'FT-034');
    CHANNEL('X3', 1, 'FT_INTERNAL'); EQ('the branch is not a channel', G_CODE, 'FT-034');
    CHANNEL('X4', 1, 'STDACLOS');    EQ('closure is not a channel', G_CODE, 'FT-034');
    CHANNEL(NULL, 1);                EQ('no reference given', G_CODE, 'FT-001');
    CHANNEL('X5', 1000);             EQ('minimum balance', G_CODE, 'FT-022');
    UPDATE FTTM_SOURCE_PREF SET RECORD_STAT = 'C' WHERE SOURCE_CODE = 'MOBILE';
    CHANNEL('X6', 1);                EQ('product closed for the channel', G_CODE, 'FT-034');
    ROLLBACK TO READY;
    UPDATE FTTM_SOURCE SET RECORD_STAT = 'C' WHERE SOURCE_CODE = 'MOBILE';
    CHANNEL('X7', 1);                EQ('closed channel', G_CODE, 'FT-034');
    ROLLBACK TO READY;

    -- A warning cannot be confirmed by the customer, so the transfer goes to a checker instead
    SET_PREF(100);
    UPDATE FTTM_PRODUCT_PREF SET SIMILAR_DAYS = 1 WHERE PRODUCT_CODE = 'IFTK';
    CHANNEL('W1', 10);                        EQ('first is posted', CONTRACT_STATE(G_REF), 'PROCESSED/A/P/SETTLED');
    CHANNEL('W2', 10); L_REF := G_REF;        EQ('similar one is accepted', G_CODE, NULL);
    EQ('and waits', CONTRACT_STATE(L_REF), 'CAPTURED/U/U/PENDING');
    SELECT SUBSTR(OPEN_WARNINGS, 1, 6) INTO L FROM VW_FT_CONTRACT WHERE CONTRACT_REF_NO = L_REF; EQ('checker sees the warning', L, 'FT-038');
    AUTHORIZE(L_REF);                         EQ('checker has to confirm', G_CODE, 'FT-039');
    AMEND(L_REF, 5);                          EQ('staff cannot change it', G_CODE, 'FT-044');
    REJECT(L_REF);
    SELECT PROCESS_STATUS || RECORD_STAT INTO L FROM FTTB_CONTRACT_MASTER WHERE CONTRACT_REF_NO = L_REF; EQ('rejected is final', L, 'REJECTEDC');
    ROLLBACK TO START_;

    -- As installed
    SELECT LISTAGG(SOURCE_CODE || ' ' || PRODUCT_CODE || ' ' || AUTO_AUTH_LIMIT, ', ')
               WITHIN GROUP (ORDER BY SOURCE_CODE, PRODUCT_CODE)
      INTO L FROM FTTM_SOURCE_PREF WHERE AUTO_AUTH_LIMIT > 0;
    EQ('no source posts without a checker', L, NULL);

    FINISH('ft_channel_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
