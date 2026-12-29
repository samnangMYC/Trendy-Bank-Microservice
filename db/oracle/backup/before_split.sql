-- Installed code before PKG_ACCOUNT_SERVICING was split. Run it to go back.
CREATE OR REPLACE PACKAGE PKG_ACCOUNT_SERVICING AS

    ------------------------------------------------------------
    -- ACC-006: request a status change
    -- P_ACTION: BLOCK, UNBLOCK, FREEZE, UNFREEZE, NO_DEBIT, ALLOW_DEBIT,
    --           NO_CREDIT, ALLOW_CREDIT, REACTIVATE (dormant account)
    ------------------------------------------------------------
    PROCEDURE SUBMIT_STATUS_CHANGE (
        P_BRANCH_CODE     IN  VARCHAR2,
        P_CUST_AC_NO      IN  VARCHAR2,
        P_ACTION          IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_REQUEST_REF_NO  OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- ACC-007: request closure
    -- The offset account receives the remaining balance. It is required unless the
    -- balance is zero, and must belong to the same customer in the same currency.
    ------------------------------------------------------------
    PROCEDURE SUBMIT_CLOSURE (
        P_BRANCH_CODE     IN  VARCHAR2,
        P_CUST_AC_NO      IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_OFFSET_BRANCH   IN  VARCHAR2 DEFAULT NULL,
        P_OFFSET_AC_NO    IN  VARCHAR2 DEFAULT NULL,
        P_REQUEST_REF_NO  OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- Checker: apply or reject an unauthorized request
    ------------------------------------------------------------
    PROCEDURE AUTHORIZE_REQUEST (
        P_REQUEST_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_ACCOUNT_STATUS  OUT VARCHAR2
    );

    PROCEDURE REJECT_REQUEST (
        P_REQUEST_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2
    );

END PKG_ACCOUNT_SERVICING;
/
CREATE OR REPLACE PACKAGE BODY PKG_ACCOUNT_SERVICING AS

    -- Internal transfer product without charges. It works in its default currency only.
    C_PAYOUT_PRODUCT CONSTANT VARCHAR2(4) := 'OWNR';

    TYPE T_CHANGE IS RECORD (
        FIELD_NAME   STTB_ACCOUNT_LOG.FIELD_NAME%TYPE,
        NEW_VALUE    VARCHAR2(1),
        LOG_CODE     STTB_ACCOUNT_LOG.ACTION_CODE%TYPE,   -- At most 10 characters
        RESTRICTION  CSTM_ACCT_RESTR_CTRL.RESTRICTION_CODE%TYPE
    );

    ------------------------------------------------------------
    -- Shared checks
    ------------------------------------------------------------
    PROCEDURE CHECK_USER (P_USER_ID IN VARCHAR2) IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM SMTB_USER
         WHERE USER_ID = TRIM(P_USER_ID)
           AND USER_STATUS = 'A'
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A'
           AND (START_DATE IS NULL OR START_DATE <= SYSDATE)
           AND (END_DATE IS NULL OR END_DATE >= TRUNC(SYSDATE));

        IF L_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20112, 'User is not an active user.');
        END IF;
    END CHECK_USER;

    PROCEDURE CHECK_TEXT (P_TEXT IN VARCHAR2, P_NAME IN VARCHAR2) IS
    BEGIN
        IF TRIM(P_TEXT) IS NULL OR LENGTH(TRIM(P_TEXT)) > 500 THEN
            RAISE_APPLICATION_ERROR(
                -20101, P_NAME || ' is required, with at most 500 characters.');
        END IF;
    END CHECK_TEXT;

    -- Locks the row, so concurrent requests and transfers on the account wait.
    FUNCTION LOCK_OPEN_ACCOUNT (
        P_BRANCH_CODE  IN VARCHAR2,
        P_CUST_AC_NO   IN VARCHAR2
    ) RETURN STTM_CUST_ACCOUNT%ROWTYPE IS
        L_ACCOUNT STTM_CUST_ACCOUNT%ROWTYPE;
    BEGIN
        IF TRIM(P_BRANCH_CODE) IS NULL OR TRIM(P_CUST_AC_NO) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20101, 'Branch and account number are required.');
        END IF;

        SELECT *
          INTO L_ACCOUNT
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = TRIM(P_BRANCH_CODE)
           AND CUST_AC_NO = TRIM(P_CUST_AC_NO)
           FOR UPDATE;

        IF L_ACCOUNT.RECORD_STAT = 'C' THEN
            RAISE_APPLICATION_ERROR(-20103, 'Account is closed.');
        END IF;

        IF L_ACCOUNT.AUTH_STAT = 'U' THEN
            RAISE_APPLICATION_ERROR(-20104, 'Account is not yet authorized.');
        END IF;

        RETURN L_ACCOUNT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20102, 'Account not found.');
    END LOCK_OPEN_ACCOUNT;

    PROCEDURE CHECK_NO_PENDING_REQUEST (P_ACCOUNT IN STTM_CUST_ACCOUNT%ROWTYPE) IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM CSTM_ACCT_SERVICE_REQ
         WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
           AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO
           AND AUTH_STAT = 'U';

        IF L_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20111, 'Account already has a request waiting for authorization.');
        END IF;
    END CHECK_NO_PENDING_REQUEST;

    ------------------------------------------------------------
    -- Status change rules
    ------------------------------------------------------------
    FUNCTION RESOLVE_ACTION (P_ACTION IN VARCHAR2) RETURN T_CHANGE IS
        L_CHANGE T_CHANGE;
    BEGIN
        L_CHANGE := CASE P_ACTION
            WHEN 'BLOCK'        THEN T_CHANGE('AC_STAT_BLOCK',   'Y', 'BLOCK',      NULL)
            WHEN 'UNBLOCK'      THEN T_CHANGE('AC_STAT_BLOCK',   'N', 'UNBLOCK',    NULL)
            WHEN 'FREEZE'       THEN T_CHANGE('AC_STAT_FROZEN',  'Y', 'FREEZE',     NULL)
            WHEN 'UNFREEZE'     THEN T_CHANGE('AC_STAT_FROZEN',  'N', 'UNFREEZE',   'FROZEN')
            WHEN 'NO_DEBIT'     THEN T_CHANGE('AC_STAT_NO_DR',   'Y', 'NO_DR',      NULL)
            WHEN 'ALLOW_DEBIT'  THEN T_CHANGE('AC_STAT_NO_DR',   'N', 'ALLOW_DR',   'NO_DEBIT')
            WHEN 'NO_CREDIT'    THEN T_CHANGE('AC_STAT_NO_CR',   'Y', 'NO_CR',      NULL)
            WHEN 'ALLOW_CREDIT' THEN T_CHANGE('AC_STAT_NO_CR',   'N', 'ALLOW_CR',   'NO_CREDIT')
            WHEN 'REACTIVATE'   THEN T_CHANGE('AC_STAT_DORMANT', 'N', 'REACTIVATE', NULL)
        END;

        IF L_CHANGE.FIELD_NAME IS NULL THEN
            RAISE_APPLICATION_ERROR(-20105, 'Unsupported status action.');
        END IF;

        RETURN L_CHANGE;
    END RESOLVE_ACTION;

    PROCEDURE CHECK_STATUS_CHANGE (
        P_ACCOUNT  IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_CHANGE   IN T_CHANGE
    ) IS
        L_CURRENT VARCHAR2(1);
        L_COUNT   NUMBER;
    BEGIN
        L_CURRENT := CASE P_CHANGE.FIELD_NAME
                         WHEN 'AC_STAT_BLOCK'   THEN P_ACCOUNT.AC_STAT_BLOCK
                         WHEN 'AC_STAT_FROZEN'  THEN P_ACCOUNT.AC_STAT_FROZEN
                         WHEN 'AC_STAT_NO_DR'   THEN P_ACCOUNT.AC_STAT_NO_DR
                         WHEN 'AC_STAT_NO_CR'   THEN P_ACCOUNT.AC_STAT_NO_CR
                         WHEN 'AC_STAT_DORMANT' THEN P_ACCOUNT.AC_STAT_DORMANT
                     END;

        IF L_CURRENT = P_CHANGE.NEW_VALUE THEN
            RAISE_APPLICATION_ERROR(-20106, 'Account already has this status.');
        END IF;

        -- A restriction approved through CSTM_ACCT_RESTR_REQ needs its own release request.
        IF P_CHANGE.RESTRICTION IS NOT NULL THEN
            SELECT COUNT(*)
              INTO L_COUNT
              FROM CSTM_ACCT_RESTR_CTRL
             WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
               AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO
               AND RESTRICTION_CODE = P_CHANGE.RESTRICTION
               AND CTRL_STATUS = 'ACTIVE';

            IF L_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20107, 'Restriction is held by an approved restriction request.');
            END IF;
        END IF;
    END CHECK_STATUS_CHANGE;

    ------------------------------------------------------------
    -- Closure rules
    ------------------------------------------------------------
    PROCEDURE CHECK_CLOSURE (
        P_ACCOUNT        IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_OFFSET_BRANCH  IN VARCHAR2,
        P_OFFSET_AC_NO   IN VARCHAR2
    ) IS
        L_COUNT NUMBER;
    BEGIN
        IF P_ACCOUNT.AC_STAT_FROZEN = 'Y' OR P_ACCOUNT.AC_STAT_BLOCK = 'Y' THEN
            RAISE_APPLICATION_ERROR(-20108, 'Account is frozen or blocked.');
        END IF;

        IF P_ACCOUNT.ACY_CURR_BALANCE < 0 THEN
            RAISE_APPLICATION_ERROR(-20109, 'Account is overdrawn.');
        END IF;

        SELECT (SELECT COUNT(*)
                  FROM CATM_AMOUNT_BLOCKS
                 WHERE BRANCH = P_ACCOUNT.BRANCH_CODE
                   AND ACCOUNT = P_ACCOUNT.CUST_AC_NO
                   AND RECORD_STAT = 'O'
                   AND (EXPIRY_DATE IS NULL OR EXPIRY_DATE >= TRUNC(SYSDATE)))
             + (SELECT COUNT(*)
                  FROM FTTB_CONTRACT_MASTER
                 WHERE PROCESS_STATUS IN ('CAPTURED', 'AUTHORIZED')
                   AND (   (DR_ACC_BRN = P_ACCOUNT.BRANCH_CODE AND DR_ACCOUNT = P_ACCOUNT.CUST_AC_NO)
                        OR (CR_ACC_BRN = P_ACCOUNT.BRANCH_CODE AND CR_ACCOUNT = P_ACCOUNT.CUST_AC_NO)))
          INTO L_COUNT
          FROM DUAL;

        IF L_COUNT > 0
           OR P_ACCOUNT.ACY_BLOCKED_AMOUNT <> 0
           OR P_ACCOUNT.ACY_UNCOLLECTED <> 0
           OR P_ACCOUNT.ACY_UNAUTH_DR <> 0
           OR P_ACCOUNT.ACY_UNAUTH_CR <> 0
        THEN
            RAISE_APPLICATION_ERROR(
                -20110, 'Account has blocked or uncleared amounts, or unprocessed transfers.');
        END IF;

        -- Interest accrued after the last liquidation
        SELECT COUNT(*)
          INTO L_COUNT
          FROM ICTB_ACC_PR
         WHERE BRN = P_ACCOUNT.BRANCH_CODE
           AND ACC = P_ACCOUNT.CUST_AC_NO
           AND RECORD_STAT = 'O'
           AND LAST_ACCR_DT > NVL(LAST_LIQ_DT, LAST_ACCR_DT - 1);

        IF L_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(-20115, 'Liquidate the accrued interest before closure.');
        END IF;

        IF P_OFFSET_AC_NO IS NULL THEN
            IF P_ACCOUNT.ACY_CURR_BALANCE > 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20114, 'An offset account is required to pay out the balance.');
            END IF;
            RETURN;
        END IF;

        SELECT COUNT(*)
          INTO L_COUNT
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = P_OFFSET_BRANCH
           AND CUST_AC_NO = P_OFFSET_AC_NO
           AND CUST_NO = P_ACCOUNT.CUST_NO
           AND CCY = P_ACCOUNT.CCY
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A'
           AND NOT (BRANCH_CODE = P_ACCOUNT.BRANCH_CODE AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO);

        IF L_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20114,
                'Offset account must be another open account of the customer in the same currency.');
        END IF;
    END CHECK_CLOSURE;

    ------------------------------------------------------------
    -- Requests
    ------------------------------------------------------------
    FUNCTION CREATE_REQUEST (
        P_FUNCTION_ID    IN VARCHAR2,
        P_ACTION         IN VARCHAR2,
        P_ACCOUNT        IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_REASON         IN VARCHAR2,
        P_MAKER_ID       IN VARCHAR2,
        P_OFFSET_BRANCH  IN VARCHAR2 DEFAULT NULL,
        P_OFFSET_AC_NO   IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        L_ID      CSTM_ACCT_SERVICE_REQ.REQUEST_ID%TYPE := SEQ_ACCT_SERVICE_REQ.NEXTVAL;
        L_REF_NO  CSTM_ACCT_SERVICE_REQ.REQUEST_REF_NO%TYPE;
    BEGIN
        -- 16 characters, the longest reference the transfer tables accept.
        L_REF_NO := 'ASR' || TO_CHAR(SYSDATE, 'YYMMDD') || LPAD(TO_CHAR(L_ID), 7, '0');

        INSERT INTO CSTM_ACCT_SERVICE_REQ (
            REQUEST_ID, REQUEST_REF_NO, FUNCTION_ID, ACTION_CODE,
            BRANCH_CODE, CUST_AC_NO, CUST_NO, REASON,
            OFFSET_BRANCH, OFFSET_AC_NO, MAKER_ID
        ) VALUES (
            L_ID, L_REF_NO, P_FUNCTION_ID, P_ACTION,
            P_ACCOUNT.BRANCH_CODE, P_ACCOUNT.CUST_AC_NO, P_ACCOUNT.CUST_NO, TRIM(P_REASON),
            P_OFFSET_BRANCH, P_OFFSET_AC_NO, TRIM(P_MAKER_ID)
        );

        RETURN L_REF_NO;
    END CREATE_REQUEST;

    PROCEDURE SUBMIT_STATUS_CHANGE (
        P_BRANCH_CODE     IN  VARCHAR2,
        P_CUST_AC_NO      IN  VARCHAR2,
        P_ACTION          IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_REQUEST_REF_NO  OUT VARCHAR2
    ) IS
        L_ACTION   VARCHAR2(30) := UPPER(SUBSTR(TRIM(P_ACTION), 1, 30));
        L_ACCOUNT  STTM_CUST_ACCOUNT%ROWTYPE;
    BEGIN
        SAVEPOINT SP_STATUS_CHANGE;

        CHECK_TEXT(P_REASON, 'Reason');
        CHECK_USER(P_MAKER_ID);
        L_ACCOUNT := LOCK_OPEN_ACCOUNT(P_BRANCH_CODE, P_CUST_AC_NO);
        CHECK_NO_PENDING_REQUEST(L_ACCOUNT);
        CHECK_STATUS_CHANGE(L_ACCOUNT, RESOLVE_ACTION(L_ACTION));

        P_REQUEST_REF_NO := CREATE_REQUEST(
            'STDSTCHN', L_ACTION, L_ACCOUNT, P_REASON, P_MAKER_ID);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_STATUS_CHANGE;
            RAISE;
    END SUBMIT_STATUS_CHANGE;

    PROCEDURE SUBMIT_CLOSURE (
        P_BRANCH_CODE     IN  VARCHAR2,
        P_CUST_AC_NO      IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_OFFSET_BRANCH   IN  VARCHAR2 DEFAULT NULL,
        P_OFFSET_AC_NO    IN  VARCHAR2 DEFAULT NULL,
        P_REQUEST_REF_NO  OUT VARCHAR2
    ) IS
        L_ACCOUNT        STTM_CUST_ACCOUNT%ROWTYPE;
        L_OFFSET_AC_NO   VARCHAR2(4000) := TRIM(P_OFFSET_AC_NO);
        L_OFFSET_BRANCH  VARCHAR2(4000);
    BEGIN
        SAVEPOINT SP_CLOSURE;

        CHECK_TEXT(P_REASON, 'Reason');
        CHECK_USER(P_MAKER_ID);
        L_ACCOUNT := LOCK_OPEN_ACCOUNT(P_BRANCH_CODE, P_CUST_AC_NO);
        CHECK_NO_PENDING_REQUEST(L_ACCOUNT);

        -- The offset branch defaults to the branch of the account being closed.
        IF L_OFFSET_AC_NO IS NOT NULL THEN
            L_OFFSET_BRANCH := NVL(TRIM(P_OFFSET_BRANCH), L_ACCOUNT.BRANCH_CODE);
        END IF;
        CHECK_CLOSURE(L_ACCOUNT, L_OFFSET_BRANCH, L_OFFSET_AC_NO);

        P_REQUEST_REF_NO := CREATE_REQUEST(
            'STDACLOS', 'CLOSE', L_ACCOUNT, P_REASON, P_MAKER_ID,
            L_OFFSET_BRANCH, L_OFFSET_AC_NO);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_CLOSURE;
            RAISE;
    END SUBMIT_CLOSURE;

    ------------------------------------------------------------
    -- Authorization
    ------------------------------------------------------------
    FUNCTION LOCK_REQUEST (
        P_REQUEST_REF_NO  IN VARCHAR2,
        P_CHECKER_ID      IN VARCHAR2
    ) RETURN CSTM_ACCT_SERVICE_REQ%ROWTYPE IS
        L_REQUEST CSTM_ACCT_SERVICE_REQ%ROWTYPE;
    BEGIN
        CHECK_USER(P_CHECKER_ID);

        SELECT *
          INTO L_REQUEST
          FROM CSTM_ACCT_SERVICE_REQ
         WHERE REQUEST_REF_NO = TRIM(P_REQUEST_REF_NO)
           AND AUTH_STAT = 'U'
           FOR UPDATE;

        IF L_REQUEST.MAKER_ID = TRIM(P_CHECKER_ID) THEN
            RAISE_APPLICATION_ERROR(-20117, 'Maker cannot authorize or reject the request.');
        END IF;

        RETURN L_REQUEST;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20116, 'Request does not exist or is not waiting for authorization.');
    END LOCK_REQUEST;

    -- Pays the whole balance to the offset account and returns the FT reference.
    FUNCTION PAY_OUT (
        P_REQUEST  IN CSTM_ACCT_SERVICE_REQ%ROWTYPE,
        P_ACCOUNT  IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_CHECKER  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        L_FT         FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_ERR_CODE   VARCHAR2(4000);
        L_ERR_PARAMS VARCHAR2(4000);
        L_BALANCE    NUMBER;
    BEGIN
        L_FT.PRODUCT_CODE := C_PAYOUT_PRODUCT;
        L_FT.SOURCE_CODE  := 'STDACLOS';
        L_FT.SOURCE_REF   := P_REQUEST.REQUEST_REF_NO;
        L_FT.BRANCH_CODE  := P_ACCOUNT.BRANCH_CODE;
        L_FT.DR_ACC_BRN   := P_ACCOUNT.BRANCH_CODE;
        L_FT.DR_ACCOUNT   := P_ACCOUNT.CUST_AC_NO;
        L_FT.CR_ACC_BRN   := P_REQUEST.OFFSET_BRANCH;
        L_FT.CR_ACCOUNT   := P_REQUEST.OFFSET_AC_NO;
        L_FT.DR_CCY       := P_ACCOUNT.CCY;
        L_FT.DR_AMOUNT    := P_ACCOUNT.ACY_CURR_BALANCE;
        L_FT.NARRATIVE    := 'Account closure ' || P_REQUEST.REQUEST_REF_NO;
        L_FT.MAKER_ID     := P_REQUEST.MAKER_ID;

        BEGIN
            IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                       FTPKS_FTDTRONL_MAIN.C_NEW, L_FT, L_ERR_CODE, L_ERR_PARAMS) THEN
                RAISE_APPLICATION_ERROR(-20113, L_ERR_CODE || ': ' || L_ERR_PARAMS);
            END IF;
            L_FT.CHECKER_ID := P_CHECKER;
            IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                       FTPKS_FTDTRONL_MAIN.C_AUTH, L_FT, L_ERR_CODE, L_ERR_PARAMS) THEN
                RAISE_APPLICATION_ERROR(-20113, L_ERR_CODE || ': ' || L_ERR_PARAMS);
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                RAISE_APPLICATION_ERROR(
                    -20113,
                    'Payout failed: ' || SUBSTR(REGEXP_REPLACE(SQLERRM, 'ORA-[0-9]{5}: '), 1, 400));
        END;

        SELECT ACY_CURR_BALANCE
          INTO L_BALANCE
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
           AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO;

        IF L_BALANCE <> 0 THEN
            RAISE_APPLICATION_ERROR(-20113, 'Payout failed: balance is not zero afterwards.');
        END IF;

        RETURN L_FT.CONTRACT_REF_NO;
    END PAY_OUT;

    -- Changes one field on the account and its STTB_ACCOUNT copy, and logs it.
    PROCEDURE CHANGE_ACCOUNT (
        P_REQUEST  IN CSTM_ACCT_SERVICE_REQ%ROWTYPE,
        P_ACCOUNT  IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_FIELD    IN VARCHAR2,
        P_OLD      IN VARCHAR2,
        P_NEW      IN VARCHAR2,
        P_LOG_CODE IN VARCHAR2,
        P_CHECKER  IN VARCHAR2
    ) IS
        L_MOD_NO STTM_CUST_ACCOUNT.MOD_NO%TYPE;
    BEGIN
        -- The log key is branch, account and MOD_NO, so never reuse a logged number.
        SELECT GREATEST(P_ACCOUNT.MOD_NO, NVL(MAX(MOD_NO), 0)) + 1
          INTO L_MOD_NO
          FROM STTB_ACCOUNT_LOG
         WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
           AND ACCOUNT_NUMBER = P_ACCOUNT.CUST_AC_NO;

        UPDATE STTM_CUST_ACCOUNT
           SET AC_STAT_BLOCK    = DECODE(P_FIELD, 'AC_STAT_BLOCK',   P_NEW, AC_STAT_BLOCK),
               AC_STAT_FROZEN   = DECODE(P_FIELD, 'AC_STAT_FROZEN',  P_NEW, AC_STAT_FROZEN),
               AC_STAT_NO_DR    = DECODE(P_FIELD, 'AC_STAT_NO_DR',   P_NEW, AC_STAT_NO_DR),
               AC_STAT_NO_CR    = DECODE(P_FIELD, 'AC_STAT_NO_CR',   P_NEW, AC_STAT_NO_CR),
               AC_STAT_DORMANT  = DECODE(P_FIELD, 'AC_STAT_DORMANT', P_NEW, AC_STAT_DORMANT),
               RECORD_STAT      = DECODE(P_FIELD, 'RECORD_STAT',     P_NEW, RECORD_STAT),
               MOD_NO           = L_MOD_NO,
               MAKER_ID         = P_REQUEST.MAKER_ID,
               MAKER_DT_STAMP   = P_REQUEST.MAKER_DT_STAMP,
               CHECKER_ID       = P_CHECKER,
               CHECKER_DT_STAMP = SYSDATE
         WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
           AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO;

        -- STTB_ACCOUNT has no block flag for customer accounts, and may have no row.
        UPDATE STTB_ACCOUNT
           SET AC_STAT_FROZEN   = DECODE(P_FIELD, 'AC_STAT_FROZEN',  P_NEW, AC_STAT_FROZEN),
               AC_STAT_NO_DR    = DECODE(P_FIELD, 'AC_STAT_NO_DR',   P_NEW, AC_STAT_NO_DR),
               AC_STAT_NO_CR    = DECODE(P_FIELD, 'AC_STAT_NO_CR',   P_NEW, AC_STAT_NO_CR),
               AC_STAT_DORMANT  = DECODE(P_FIELD, 'AC_STAT_DORMANT', P_NEW, AC_STAT_DORMANT),
               AC_GL_REC_STATUS = DECODE(P_FIELD, 'RECORD_STAT',     P_NEW, AC_GL_REC_STATUS)
         WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
           AND AC_GL_NO = P_ACCOUNT.CUST_AC_NO
           AND AC_OR_GL = 'A';

        IF P_FIELD = 'AC_STAT_DORMANT' THEN
            UPDATE STTM_CUST_ACCOUNT_DORMANCY
               SET DORMANCY_END_DT = TRUNC(SYSDATE)
             WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
               AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO
               AND DORMANCY_END_DT IS NULL;
        END IF;

        INSERT INTO STTB_ACCOUNT_LOG (
            BRANCH_CODE, ACCOUNT_NUMBER, AC_OR_GL, ACTION_CODE, MOD_NO,
            MAKER_ID, MAKER_DT_STAMP, CHECKER_ID, CHECKER_DT_STAMP, EVENT_STATUS,
            FIELD_NAME, OLD_VALUE, NEW_VALUE, TABLE_NAME
        ) VALUES (
            P_ACCOUNT.BRANCH_CODE, P_ACCOUNT.CUST_AC_NO, 'A', P_LOG_CODE, L_MOD_NO,
            P_REQUEST.MAKER_ID, P_REQUEST.MAKER_DT_STAMP, P_CHECKER, SYSDATE, 'S',
            P_FIELD, P_OLD, P_NEW, 'STTM_CUST_ACCOUNT'
        );
    END CHANGE_ACCOUNT;

    PROCEDURE AUTHORIZE_REQUEST (
        P_REQUEST_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_ACCOUNT_STATUS  OUT VARCHAR2
    ) IS
        L_CHECKER     CSTM_ACCT_SERVICE_REQ.CHECKER_ID%TYPE;
        L_REQUEST     CSTM_ACCT_SERVICE_REQ%ROWTYPE;
        L_ACCOUNT     STTM_CUST_ACCOUNT%ROWTYPE;
        L_CHANGE      T_CHANGE;
        L_PAYOUT_REF  CSTM_ACCT_SERVICE_REQ.PAYOUT_REF_NO%TYPE;
    BEGIN
        SAVEPOINT SP_AUTHORIZE;

        L_REQUEST := LOCK_REQUEST(P_REQUEST_REF_NO, P_CHECKER_ID);
        L_CHECKER := TRIM(P_CHECKER_ID);
        L_ACCOUNT := LOCK_OPEN_ACCOUNT(L_REQUEST.BRANCH_CODE, L_REQUEST.CUST_AC_NO);

        -- The account may have changed since the request, so every rule is checked again.
        IF L_REQUEST.FUNCTION_ID = 'STDSTCHN' THEN
            L_CHANGE := RESOLVE_ACTION(L_REQUEST.ACTION_CODE);
            CHECK_STATUS_CHANGE(L_ACCOUNT, L_CHANGE);
            CHANGE_ACCOUNT(L_REQUEST, L_ACCOUNT, L_CHANGE.FIELD_NAME,
                           CASE L_CHANGE.NEW_VALUE WHEN 'Y' THEN 'N' ELSE 'Y' END,
                           L_CHANGE.NEW_VALUE, L_CHANGE.LOG_CODE, L_CHECKER);
        ELSE
            CHECK_CLOSURE(L_ACCOUNT, L_REQUEST.OFFSET_BRANCH, L_REQUEST.OFFSET_AC_NO);
            IF L_ACCOUNT.ACY_CURR_BALANCE > 0 THEN
                L_PAYOUT_REF := PAY_OUT(L_REQUEST, L_ACCOUNT, L_CHECKER);
            END IF;
            CHANGE_ACCOUNT(L_REQUEST, L_ACCOUNT, 'RECORD_STAT', 'O', 'C', 'CLOSE', L_CHECKER);
        END IF;

        UPDATE CSTM_ACCT_SERVICE_REQ
           SET AUTH_STAT        = 'A',
               CHECKER_ID       = L_CHECKER,
               CHECKER_DT_STAMP = SYSDATE,
               PAYOUT_REF_NO    = L_PAYOUT_REF,
               PAYOUT_AMOUNT    = CASE WHEN L_PAYOUT_REF IS NOT NULL
                                       THEN L_ACCOUNT.ACY_CURR_BALANCE END
         WHERE REQUEST_ID = L_REQUEST.REQUEST_ID;

        SELECT ACCOUNT_STATUS
          INTO P_ACCOUNT_STATUS
          FROM VW_ACCOUNT_SEARCH
         WHERE BRANCH_CODE = L_ACCOUNT.BRANCH_CODE
           AND ACCOUNT_NO = L_ACCOUNT.CUST_AC_NO;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_AUTHORIZE;
            RAISE;
    END AUTHORIZE_REQUEST;

    PROCEDURE REJECT_REQUEST (
        P_REQUEST_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2
    ) IS
        L_REQUEST CSTM_ACCT_SERVICE_REQ%ROWTYPE;
    BEGIN
        SAVEPOINT SP_REJECT;

        CHECK_TEXT(P_REMARKS, 'Remarks');
        L_REQUEST := LOCK_REQUEST(P_REQUEST_REF_NO, P_CHECKER_ID);

        UPDATE CSTM_ACCT_SERVICE_REQ
           SET AUTH_STAT        = 'R',
               CHECKER_ID       = TRIM(P_CHECKER_ID),
               CHECKER_DT_STAMP = SYSDATE,
               CHECKER_REMARKS  = TRIM(P_REMARKS)
         WHERE REQUEST_ID = L_REQUEST.REQUEST_ID;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_REJECT;
            RAISE;
    END REJECT_REQUEST;

END PKG_ACCOUNT_SERVICING;
/
CREATE OR REPLACE PACKAGE GWPKS_FTSERVICE AUTHID DEFINER AS

    -- Every procedure leaves P_ERR_CODE null on success. Otherwise it holds an FT-... code,
    -- P_ERR_PARAMS holds the text, and nothing was changed. The caller commits.

    ------------------------------------------------------------
    -- TRF-001: enter an unauthorized internal transfer
    ------------------------------------------------------------
    PROCEDURE PR_NEW(
        P_SOURCE_REF      IN  VARCHAR2,   -- Idempotency key, at most 16 characters
        P_DR_ACC_BRN      IN  VARCHAR2,
        P_DR_ACCOUNT      IN  VARCHAR2,
        P_CR_ACC_BRN      IN  VARCHAR2,
        P_CR_ACCOUNT      IN  VARCHAR2,
        P_CCY             IN  VARCHAR2,
        P_AMOUNT          IN  NUMBER,
        P_VALUE_DATE      IN  DATE,       -- Null or today
        P_NARRATIVE       IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_CONTRACT_REF_NO OUT VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- TRF-003: authorize and post in one unit
    ------------------------------------------------------------
    PROCEDURE PR_AUTHORIZE(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- TRF-004: reject an unauthorized transfer
    ------------------------------------------------------------
    PROCEDURE PR_REJECT(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

END GWPKS_FTSERVICE;
/
CREATE OR REPLACE PACKAGE BODY GWPKS_FTSERVICE AS

    -- Same rule as CHECK_USER in PKG_ACCOUNT_SERVICING.
    FUNCTION FN_CHECK_USER(
        P_USER_ID    IN VARCHAR2,
        P_ERR_CODE   IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM SMTB_USER
         WHERE USER_ID = P_USER_ID
           AND USER_STATUS = 'A'
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A'
           AND (START_DATE IS NULL OR START_DATE <= SYSDATE)
           AND (END_DATE IS NULL OR END_DATE >= TRUNC(SYSDATE));

        IF L_COUNT = 0 THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-026', 'User is not an active user.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        RETURN TRUE;
    END FN_CHECK_USER;

    PROCEDURE PR_NEW(
        P_SOURCE_REF      IN  VARCHAR2,
        P_DR_ACC_BRN      IN  VARCHAR2,
        P_DR_ACCOUNT      IN  VARCHAR2,
        P_CR_ACC_BRN      IN  VARCHAR2,
        P_CR_ACCOUNT      IN  VARCHAR2,
        P_CCY             IN  VARCHAR2,
        P_AMOUNT          IN  NUMBER,
        P_VALUE_DATE      IN  DATE,
        P_NARRATIVE       IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_CONTRACT_REF_NO OUT VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        SAVEPOINT SP_FTSERVICE_NEW;

        IF TRIM(P_SOURCE_REF) IS NULL OR LENGTH(TRIM(P_SOURCE_REF)) > 16 THEN
            P_ERR_CODE   := 'FT-001';
            P_ERR_PARAMS := 'Source reference is required, with at most 16 characters.';
            RETURN;
        END IF;
        IF NOT FN_CHECK_USER(TRIM(P_MAKER_ID), P_ERR_CODE, P_ERR_PARAMS) THEN
            RETURN;
        END IF;

        L_FT.SOURCE_CODE     := FTPKS_FTDTRONL_UTILS.C_SOURCE_INTERNAL;
        L_FT.SOURCE_REF      := TRIM(P_SOURCE_REF);
        L_FT.CONTRACT_REF_NO := FTPKS_FTDTRONL_UTILS.FN_NEW_CONTRACT_REF;
        -- Unique over all contracts in CSTB_CONTRACT, so it must not depend on the source.
        L_FT.USER_REF_NO     := L_FT.CONTRACT_REF_NO;
        L_FT.DR_ACC_BRN      := TRIM(P_DR_ACC_BRN);
        L_FT.DR_ACCOUNT      := TRIM(P_DR_ACCOUNT);
        L_FT.CR_ACC_BRN      := TRIM(P_CR_ACC_BRN);
        L_FT.CR_ACCOUNT      := TRIM(P_CR_ACCOUNT);
        L_FT.DR_CCY          := UPPER(TRIM(P_CCY));
        L_FT.DR_AMOUNT       := P_AMOUNT;
        L_FT.VALUE_DATE      := P_VALUE_DATE;
        L_FT.NARRATIVE       := TRIM(P_NARRATIVE);
        L_FT.MAKER_ID        := TRIM(P_MAKER_ID);

        IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                   FTPKS_FTDTRONL_MAIN.C_NEW, L_FT, P_ERR_CODE, P_ERR_PARAMS) THEN
            RETURN;
        END IF;

        INSERT INTO FTTB_CONTRACT_MCK(CONTRACT_REF_NO, APPROVAL_NO, DECISION, MAKER_ID)
        VALUES(L_FT.CONTRACT_REF_NO, 1, 'PENDING', L_FT.MAKER_ID);

        P_CONTRACT_REF_NO := L_FT.CONTRACT_REF_NO;
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
            ROLLBACK TO SP_FTSERVICE_NEW;
    END PR_NEW;

    -- Runs the checker's decision and records it.
    PROCEDURE PR_DECIDE(
        P_ACTION_CODE     IN  VARCHAR2,
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_DECISION        IN  VARCHAR2,
        P_COMMENTS        IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        SAVEPOINT SP_FTSERVICE_DECIDE;

        IF NOT FN_CHECK_USER(TRIM(P_CHECKER_ID), P_ERR_CODE, P_ERR_PARAMS) THEN
            RETURN;
        END IF;
        IF LENGTH(TRIM(P_CONTRACT_REF_NO)) > 30 THEN
            P_ERR_CODE   := 'FT-019';
            P_ERR_PARAMS := 'Transfer does not exist.';
            RETURN;
        END IF;

        L_FT.SOURCE_CODE     := FTPKS_FTDTRONL_UTILS.C_SOURCE_INTERNAL;
        L_FT.CONTRACT_REF_NO := TRIM(P_CONTRACT_REF_NO);
        L_FT.CHECKER_ID      := TRIM(P_CHECKER_ID);
        IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(P_ACTION_CODE, L_FT, P_ERR_CODE, P_ERR_PARAMS) THEN
            RETURN;
        END IF;

        UPDATE FTTB_CONTRACT_MCK
           SET DECISION = P_DECISION, CHECKER_ID = L_FT.CHECKER_ID,
               DECISION_DATE = SYSTIMESTAMP, COMMENTS = P_COMMENTS
         WHERE CONTRACT_REF_NO = L_FT.CONTRACT_REF_NO
           AND APPROVAL_NO = 1;
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
            ROLLBACK TO SP_FTSERVICE_DECIDE;
    END PR_DECIDE;

    PROCEDURE PR_AUTHORIZE(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
    BEGIN
        PR_DECIDE(FTPKS_FTDTRONL_MAIN.C_AUTH, P_CONTRACT_REF_NO, P_CHECKER_ID,
                  'APPROVED', NULL, P_ERR_CODE, P_ERR_PARAMS);
    END PR_AUTHORIZE;

    PROCEDURE PR_REJECT(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
    BEGIN
        IF TRIM(P_REMARKS) IS NULL OR LENGTH(TRIM(P_REMARKS)) > 500 THEN
            P_ERR_CODE   := 'FT-027';
            P_ERR_PARAMS := 'Remarks are required, with at most 500 characters.';
            RETURN;
        END IF;
        PR_DECIDE(FTPKS_FTDTRONL_MAIN.C_DELETE, P_CONTRACT_REF_NO, P_CHECKER_ID,
                  'REJECTED', TRIM(P_REMARKS), P_ERR_CODE, P_ERR_PARAMS);
    END PR_REJECT;

END GWPKS_FTSERVICE;
/
