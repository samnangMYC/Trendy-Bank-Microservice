-- FT packages and PKG_ACCOUNT_SERVICING before the move to FLEXCUBE package names. Run it to roll back,
-- together with OracleTransferAdapter calling FTPKS_FTDTRONL_WS.
SET DEFINE OFF
SET SQLBLANKLINES ON
CREATE OR REPLACE PACKAGE FTPKS_FTDTRONL_MAIN AS

    TYPE TY_FTDTRONL IS RECORD(
        FUNCTION_ID       VARCHAR2(8),
        ACTION_CODE       VARCHAR2(10),
        PRODUCT_CODE      VARCHAR2(4),
        SOURCE_CODE       VARCHAR2(20),
        SOURCE_REF        VARCHAR2(30),
        CONTRACT_REF_NO   VARCHAR2(30),
        USER_REF_NO       VARCHAR2(30),
        BRANCH_CODE       VARCHAR2(3),
        CUSTOMER          VARCHAR2(20),
        FT_TYPE           VARCHAR2(1),
        DR_ACC_BRN        VARCHAR2(3),
        DR_ACCOUNT        VARCHAR2(20),
        CR_ACC_BRN        VARCHAR2(3),
        CR_ACCOUNT        VARCHAR2(20),
        DR_CCY            VARCHAR2(3),
        CR_CCY            VARCHAR2(3),
        DR_AMOUNT         NUMBER(22,3),
        CR_AMOUNT         NUMBER(22,3),
        EXCH_RATE         NUMBER(22,10),
        BOOK_DATE         DATE,
        VALUE_DATE        DATE,
        NARRATIVE         VARCHAR2(255),
        MAKER_ID          VARCHAR2(30),
        CHECKER_ID        VARCHAR2(30)
    );

END FTPKS_FTDTRONL_MAIN;
/
CREATE OR REPLACE PACKAGE FTPKS_FTDTRONL_CUSTOM AS
    -- Local lab equivalents of the five FTDTRONL extension hooks.
    FUNCTION FN_PRE_DEFAULT_AND_VALIDATE(
        P_FTDTRONL IN OUT NOCOPY FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_POST_DEFAULT_AND_VALIDATE(
        P_FTDTRONL IN OUT NOCOPY FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) RETURN BOOLEAN;

    -- Signature retained from the function declaration supplied in chat.
    FUNCTION FN_PRE_UPLOAD_DB(
        P_SOURCE IN VARCHAR2,
        P_SOURCE_OPERATION IN VARCHAR2,
        P_FUNCTION_ID IN VARCHAR2,
        P_ACTION_CODE IN VARCHAR2,
        P_CHILD_FUNCTION IN VARCHAR2,
        P_POST_UPL_STAT IN VARCHAR2,
        P_MULTI_TRIP_ID IN VARCHAR2,
        P_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_PREV_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_WRK_FTDTRONL IN OUT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_POST_UPLOAD_DB(
        P_SOURCE IN VARCHAR2,
        P_SOURCE_OPERATION IN VARCHAR2,
        P_FUNCTION_ID IN VARCHAR2,
        P_ACTION_CODE IN VARCHAR2,
        P_CHILD_FUNCTION IN VARCHAR2,
        P_POST_UPL_STAT IN VARCHAR2,
        P_MULTI_TRIP_ID IN VARCHAR2,
        P_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_PREV_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_WRK_FTDTRONL IN OUT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_PRE_PROCESS(
        P_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) RETURN BOOLEAN;

    -- Lab transaction API. These procedures orchestrate the five hooks.
    PROCEDURE CREATE_TRANSFER(
        P_FTDTRONL IN OUT NOCOPY FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    );

    PROCEDURE AUTHORIZE_TRANSFER(P_CONTRACT_REF_NO IN VARCHAR2, P_CHECKER_ID IN VARCHAR2);
    PROCEDURE PROCESS_TRANSFER(P_CONTRACT_REF_NO IN VARCHAR2, P_USER_ID IN VARCHAR2);
    PROCEDURE CANCEL_TRANSFER(P_CONTRACT_REF_NO IN VARCHAR2, P_USER_ID IN VARCHAR2);
    PROCEDURE REVERSE_TRANSFER(P_CONTRACT_REF_NO IN VARCHAR2, P_USER_ID IN VARCHAR2);
    PROCEDURE EOD_ARCHIVE(P_AS_OF_DATE IN DATE);

    PROCEDURE GET_STATUS(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_PROCESS_STATUS OUT VARCHAR2,
        P_AUTH_STAT OUT VARCHAR2,
        P_ERROR OUT VARCHAR2
    );
END FTPKS_FTDTRONL_CUSTOM;
/
CREATE OR REPLACE PACKAGE FTPKS_FTDTRONL_WS AUTHID DEFINER AS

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

END FTPKS_FTDTRONL_WS;
/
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
CREATE OR REPLACE PACKAGE BODY FTPKS_FTDTRONL_CUSTOM AS

    C_BASE_CCY       CONSTANT VARCHAR2(3)  := 'KHR';
    C_LCY_RATE_TYPE  CONSTANT VARCHAR2(8)  := 'NBCREF';
    -- PKG_ACCOUNT_SERVICING pays out the whole balance when it closes an account.
    C_CLOSURE_SOURCE CONSTANT VARCHAR2(15) := 'STDACLOS';

    --------------------------------------------------------------------------
    -- Deposit GL of an account: its own GL, else its class, else the branch
    -- parameter CUST_DEP_GL_<currency>. Returns NULL if none is configured.
    --------------------------------------------------------------------------
    FUNCTION DEPOSIT_GL(
        P_BRANCH IN VARCHAR2, P_CCY IN VARCHAR2, P_CLASS IN VARCHAR2,
        P_ACCOUNT_GL IN VARCHAR2, P_DRCR IN VARCHAR2
    ) RETURN VARCHAR2 IS
        L_GL VARCHAR2(255);
    BEGIN
        SELECT COALESCE(
                   P_ACCOUNT_GL,
                   (SELECT CASE P_DRCR WHEN 'D' THEN DR_GL_LINE ELSE CR_GL_LINE END
                      FROM STTM_ACCOUNT_CLASS
                     WHERE ACCOUNT_CLASS = P_CLASS),
                   (SELECT PARAM_VALUE
                      FROM FTTM_BRANCH_PARAM
                     WHERE BRANCH_CODE = P_BRANCH
                       AND PARAM_CODE = 'CUST_DEP_GL_' || P_CCY
                       AND RECORD_STAT = 'O'
                       AND AUTH_STAT = 'A'))
          INTO L_GL
          FROM DUAL;
        RETURN L_GL;
    END DEPOSIT_GL;

    --------------------------------------------------------------------------
    -- Latest mid rate to local currency. NULL (then FT-005) if there is no rate.
    --------------------------------------------------------------------------
    FUNCTION LCY_RATE(P_BRANCH IN VARCHAR2, P_CCY IN VARCHAR2) RETURN NUMBER IS
        L_RATE NUMBER;
    BEGIN
        IF P_CCY = C_BASE_CCY THEN RETURN 1; END IF;
        SELECT MAX(MID_RATE) KEEP (DENSE_RANK LAST ORDER BY RATE_DATE, RATE_SERIAL)
          INTO L_RATE
          FROM CYTB_RATES_HISTORY
         WHERE BRANCH_CODE = P_BRANCH
           AND CCY1 = P_CCY
           AND CCY2 = C_BASE_CCY
           AND RATE_TYPE = C_LCY_RATE_TYPE;
        RETURN L_RATE;
    END LCY_RATE;

    --------------------------------------------------------------------------
    -- Lock both accounts in key order, so opposite transfers cannot deadlock.
    -- A missing account is reported later by CHECK_ACCOUNT.
    --------------------------------------------------------------------------
    PROCEDURE LOCK_ACCOUNTS(P_FT IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL) IS
        PROCEDURE LOCK_ONE(P_BRANCH IN VARCHAR2, P_ACCOUNT IN VARCHAR2) IS
        BEGIN
            FOR R IN (SELECT CUST_AC_NO FROM STTM_CUST_ACCOUNT
                       WHERE BRANCH_CODE = P_BRANCH AND CUST_AC_NO = P_ACCOUNT
                         FOR UPDATE) LOOP
                NULL;
            END LOOP;
        END LOCK_ONE;
    BEGIN
        IF P_FT.DR_ACC_BRN || '/' || P_FT.DR_ACCOUNT < P_FT.CR_ACC_BRN || '/' || P_FT.CR_ACCOUNT THEN
            LOCK_ONE(P_FT.DR_ACC_BRN, P_FT.DR_ACCOUNT);
            LOCK_ONE(P_FT.CR_ACC_BRN, P_FT.CR_ACCOUNT);
        ELSE
            LOCK_ONE(P_FT.CR_ACC_BRN, P_FT.CR_ACCOUNT);
            LOCK_ONE(P_FT.DR_ACC_BRN, P_FT.DR_ACCOUNT);
        END IF;
    END LOCK_ACCOUNTS;

    --------------------------------------------------------------------------
    -- Amounts of unauthorized transfers: P_SIGN 1 holds them, -1 releases them.
    --------------------------------------------------------------------------
    PROCEDURE CHANGE_HOLD(P_FT IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL, P_SIGN IN NUMBER) IS
    BEGIN
        UPDATE STTM_CUST_ACCOUNT
           SET ACY_UNAUTH_DR = ACY_UNAUTH_DR + P_SIGN * P_FT.DR_AMOUNT
         WHERE BRANCH_CODE = P_FT.DR_ACC_BRN AND CUST_AC_NO = P_FT.DR_ACCOUNT;
        UPDATE STTM_CUST_ACCOUNT
           SET ACY_UNAUTH_CR = ACY_UNAUTH_CR + P_SIGN * P_FT.CR_AMOUNT
         WHERE BRANCH_CODE = P_FT.CR_ACC_BRN AND CUST_AC_NO = P_FT.CR_ACCOUNT;
    END CHANGE_HOLD;

    --------------------------------------------------------------------------
    -- What the debit account can still pay, after holds and minimum balance.
    --------------------------------------------------------------------------
    FUNCTION SPENDABLE(P_FT IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL) RETURN NUMBER IS
        L_AMOUNT NUMBER;
    BEGIN
        SELECT ACY_AVL_BAL - ACY_UNAUTH_DR
               - CASE WHEN P_FT.SOURCE_CODE = C_CLOSURE_SOURCE THEN 0 ELSE MIN_REQD_BAL END
          INTO L_AMOUNT
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = P_FT.DR_ACC_BRN AND CUST_AC_NO = P_FT.DR_ACCOUNT;
        RETURN L_AMOUNT;
    END SPENDABLE;

    --------------------------------------------------------------------------
    -- Common account validation using the supplied STTM column inventory.
    --------------------------------------------------------------------------
    PROCEDURE CHECK_ACCOUNT(
        P_BRANCH IN VARCHAR2,
        P_ACCOUNT IN VARCHAR2,
        P_FOR_DEBIT IN CHAR,
        P_CCY OUT VARCHAR2,
        P_CUSTOMER OUT VARCHAR2,
        P_CUSTOMER_NAME OUT VARCHAR2,
        P_AVAILABLE OUT NUMBER,
        P_DR_GL OUT VARCHAR2,
        P_CR_GL OUT VARCHAR2,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) IS
        L_NO_DR       VARCHAR2(1);
        L_NO_CR       VARCHAR2(1);
        L_BLOCKED     VARCHAR2(1);
        L_FROZEN      VARCHAR2(1);
        L_DORMANT     VARCHAR2(1);
        L_ACC_STAT    VARCHAR2(10);
        L_ACC_AUTH    VARCHAR2(1);
        L_CUST_STAT   VARCHAR2(10);
        L_CUST_AUTH   VARCHAR2(1);
        L_CLASS       VARCHAR2(20);
        L_CLASS_COUNT NUMBER;
    BEGIN
        P_ERR_CODE := NULL;
        P_ERR_PARAMS := NULL;

        SELECT A.CCY, A.CUST_NO, NVL(C.FULL_NAME, C.SHORT_NAME),
               NVL(A.ACY_AVL_BAL, A.ACY_CURR_BALANCE), A.DR_GL, A.CR_GL,
               A.AC_STAT_NO_DR, A.AC_STAT_NO_CR, A.AC_STAT_BLOCK,
               A.AC_STAT_FROZEN, A.AC_STAT_DORMANT, A.RECORD_STAT,
               A.AUTH_STAT, C.RECORD_STAT, C.AUTH_STAT, A.ACCOUNT_CLASS
          INTO P_CCY, P_CUSTOMER, P_CUSTOMER_NAME, P_AVAILABLE, P_DR_GL, P_CR_GL,
               L_NO_DR, L_NO_CR, L_BLOCKED, L_FROZEN, L_DORMANT,
               L_ACC_STAT, L_ACC_AUTH, L_CUST_STAT, L_CUST_AUTH, L_CLASS
          FROM STTM_CUST_ACCOUNT A
          JOIN STTM_CUSTOMER C ON C.CUSTOMER_NO = A.CUST_NO
         WHERE A.BRANCH_CODE = P_BRANCH
           AND A.CUST_AC_NO = P_ACCOUNT;

        P_DR_GL := DEPOSIT_GL(P_BRANCH, P_CCY, L_CLASS, P_DR_GL, 'D');
        P_CR_GL := DEPOSIT_GL(P_BRANCH, P_CCY, L_CLASS, P_CR_GL, 'C');

        IF NVL(L_ACC_STAT, 'O') <> 'O' OR NVL(L_ACC_AUTH, 'A') <> 'A' THEN
            P_ERR_CODE := 'FT-ACC-001'; P_ERR_PARAMS := 'Account is not open/authorized.'; RETURN;
        END IF;
        IF NVL(L_CUST_STAT, 'O') <> 'O' OR NVL(L_CUST_AUTH, 'A') <> 'A' THEN
            P_ERR_CODE := 'FT-CIF-001'; P_ERR_PARAMS := 'Customer is not open/authorized.'; RETURN;
        END IF;
        IF NVL(L_BLOCKED, 'N') = 'Y' OR NVL(L_FROZEN, 'N') = 'Y' OR NVL(L_DORMANT, 'N') = 'Y' THEN
            P_ERR_CODE := 'FT-ACC-002'; P_ERR_PARAMS := 'Account is blocked, frozen or dormant.'; RETURN;
        END IF;
        IF P_FOR_DEBIT = 'Y' AND NVL(L_NO_DR, 'N') = 'Y' THEN
            P_ERR_CODE := 'FT-ACC-003'; P_ERR_PARAMS := 'Debit is not allowed on the account.'; RETURN;
        END IF;
        IF P_FOR_DEBIT = 'N' AND NVL(L_NO_CR, 'N') = 'Y' THEN
            P_ERR_CODE := 'FT-ACC-004'; P_ERR_PARAMS := 'Credit is not allowed on the account.'; RETURN;
        END IF;

        SELECT COUNT(*) INTO L_CLASS_COUNT
          FROM STTM_ACCOUNT_CLASS
         WHERE ACCOUNT_CLASS = L_CLASS
           AND NVL(RECORD_STAT, 'O') = 'O'
           AND NVL(AUTH_STAT, 'A') = 'A';
        IF L_CLASS_COUNT = 0 THEN
            P_ERR_CODE := 'FT-ACC-005'; P_ERR_PARAMS := 'Account class is missing or unauthorized.'; RETURN;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            P_ERR_CODE := 'FT-ACC-006'; P_ERR_PARAMS := 'Account or customer does not exist.';
        WHEN TOO_MANY_ROWS THEN
            P_ERR_CODE := 'FT-ACC-007'; P_ERR_PARAMS := 'Duplicate account/customer rows found.';
        WHEN OTHERS THEN
            P_ERR_CODE := 'FT-ACC-999'; P_ERR_PARAMS := SQLERRM;
    END CHECK_ACCOUNT;

    --------------------------------------------------------------------------
    -- Validate an internal, same-currency FT against customer/account/product
    -- master and configured product/currency limits.
    --------------------------------------------------------------------------
    PROCEDURE CHECK_TRANSFER(
        P_FT IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) IS
        L_DR_CCY       VARCHAR2(3);
        L_CR_CCY       VARCHAR2(3);
        L_DR_CUSTOMER  VARCHAR2(20);
        L_CR_CUSTOMER  VARCHAR2(20);
        L_DR_NAME      VARCHAR2(200);
        L_CR_NAME      VARCHAR2(200);
        L_DR_AVAIL     NUMBER;
        L_CR_AVAIL     NUMBER;
        L_DR_GL        VARCHAR2(30);
        L_DR_CR_GL     VARCHAR2(30);
        L_CR_DR_GL     VARCHAR2(30);
        L_CR_GL        VARCHAR2(30);
        L_DEF_CCY      VARCHAR2(3);
        L_CHARGE_REQ   VARCHAR2(1);
        L_TAX_REQ      VARCHAR2(1);
        L_SETTLE_REQ   VARCHAR2(1);
        L_PROD_STAT    VARCHAR2(1);
        L_PROD_AUTH    VARCHAR2(1);
        L_MIN_AMOUNT   NUMBER;
        L_MAX_AMOUNT   NUMBER;
        L_DAILY_LIMIT  NUMBER;
        L_DAILY_TOTAL  NUMBER;
    BEGIN
        P_ERR_CODE := NULL;
        P_ERR_PARAMS := NULL;

        IF P_FT.BRANCH_CODE IS NULL OR P_FT.PRODUCT_CODE IS NULL OR
           P_FT.DR_ACC_BRN IS NULL OR P_FT.DR_ACCOUNT IS NULL OR
           P_FT.CR_ACC_BRN IS NULL OR P_FT.CR_ACCOUNT IS NULL OR
           P_FT.DR_AMOUNT IS NULL OR P_FT.DR_CCY IS NULL OR
           P_FT.MAKER_ID IS NULL OR P_FT.SOURCE_REF IS NULL THEN
            P_ERR_CODE := 'FT-001'; P_ERR_PARAMS := 'Mandatory transfer information is missing.'; RETURN;
        END IF;
        IF P_FT.DR_AMOUNT <= 0 THEN
            P_ERR_CODE := 'FT-002'; P_ERR_PARAMS := 'Transfer amount must be greater than zero.'; RETURN;
        END IF;
        IF P_FT.DR_ACC_BRN = P_FT.CR_ACC_BRN AND P_FT.DR_ACCOUNT = P_FT.CR_ACCOUNT THEN
            P_ERR_CODE := 'FT-003'; P_ERR_PARAMS := 'Debit and credit accounts must be different.'; RETURN;
        END IF;
        IF P_FT.FT_TYPE <> 'N' THEN
            P_ERR_CODE := 'FT-004'; P_ERR_PARAMS := 'Only internal FT_TYPE N is supported.'; RETURN;
        END IF;
        IF NVL(P_FT.EXCH_RATE, 0) <= 0 THEN
            P_ERR_CODE := 'FT-005'; P_ERR_PARAMS := 'LCY exchange rate must be greater than zero.'; RETURN;
        END IF;

        CHECK_ACCOUNT(P_FT.DR_ACC_BRN, P_FT.DR_ACCOUNT, 'Y', L_DR_CCY, L_DR_CUSTOMER,
                      L_DR_NAME, L_DR_AVAIL, L_DR_GL, L_DR_CR_GL, P_ERR_CODE, P_ERR_PARAMS);
        IF P_ERR_CODE IS NOT NULL THEN RETURN; END IF;

        CHECK_ACCOUNT(P_FT.CR_ACC_BRN, P_FT.CR_ACCOUNT, 'N', L_CR_CCY, L_CR_CUSTOMER,
                      L_CR_NAME, L_CR_AVAIL, L_CR_DR_GL, L_CR_GL, P_ERR_CODE, P_ERR_PARAMS);
        IF P_ERR_CODE IS NOT NULL THEN RETURN; END IF;

        IF L_DR_CCY <> L_CR_CCY OR P_FT.DR_CCY <> L_DR_CCY OR
           NVL(P_FT.CR_CCY, L_DR_CCY) <> L_CR_CCY THEN
            P_ERR_CODE := 'FT-006'; P_ERR_PARAMS := 'Internal transfer must use the same account currency.'; RETURN;
        END IF;
        IF P_FT.CR_AMOUNT IS NOT NULL AND P_FT.CR_AMOUNT <> P_FT.DR_AMOUNT THEN
            P_ERR_CODE := 'FT-007'; P_ERR_PARAMS := 'Debit and credit amounts must be equal.'; RETURN;
        END IF;
        IF L_DR_GL IS NULL OR L_CR_GL IS NULL THEN
            P_ERR_CODE := 'FT-008'; P_ERR_PARAMS := 'Debit GL or credit GL is not configured on the account.'; RETURN;
        END IF;

        BEGIN
            SELECT DEFAULT_CURRENCY, CHARGE_REQUIRED, TAX_REQUIRED, SETTLEMENT_REQUIRED,
                   RECORD_STAT, AUTH_STAT
              INTO L_DEF_CCY, L_CHARGE_REQ, L_TAX_REQ, L_SETTLE_REQ, L_PROD_STAT, L_PROD_AUTH
              FROM FTTM_PRODUCT
             WHERE PRODUCT_CODE = P_FT.PRODUCT_CODE;
        EXCEPTION WHEN NO_DATA_FOUND THEN
            P_ERR_CODE := 'FT-009'; P_ERR_PARAMS := 'FT product does not exist.'; RETURN;
        END;

        IF NVL(L_PROD_STAT, 'O') <> 'O' OR NVL(L_PROD_AUTH, 'A') <> 'A' THEN
            P_ERR_CODE := 'FT-010'; P_ERR_PARAMS := 'FT product is not open/authorized.'; RETURN;
        END IF;
        IF L_DEF_CCY IS NOT NULL AND L_DEF_CCY NOT IN (L_DR_CCY, 'ALL') THEN
            P_ERR_CODE := 'FT-011'; P_ERR_PARAMS := 'Product default currency does not match account currency.'; RETURN;
        END IF;
        IF NVL(L_CHARGE_REQ, 'N') = 'Y' OR NVL(L_TAX_REQ, 'N') = 'Y' THEN
            P_ERR_CODE := 'FT-012'; P_ERR_PARAMS := 'This lab package supports no-charge/no-tax internal FT products only.'; RETURN;
        END IF;
        IF NVL(L_SETTLE_REQ, 'N') = 'Y' THEN
            P_ERR_CODE := 'FT-013'; P_ERR_PARAMS := 'External settlement product is not supported for internal FT.'; RETURN;
        END IF;

        SELECT MAX(MIN_AMOUNT), MIN(MAX_AMOUNT), MIN(DAILY_LIMIT)
          INTO L_MIN_AMOUNT, L_MAX_AMOUNT, L_DAILY_LIMIT
          FROM FTTM_LIMIT
         WHERE PRODUCT_CODE = P_FT.PRODUCT_CODE
           AND CURRENCY_CODE = L_DR_CCY
           AND NVL(RECORD_STAT, 'O') = 'O'
           AND NVL(AUTH_STAT, 'A') = 'A';

        IF L_MIN_AMOUNT IS NOT NULL AND P_FT.DR_AMOUNT < L_MIN_AMOUNT THEN
            P_ERR_CODE := 'FT-014'; P_ERR_PARAMS := 'Transfer amount is below configured minimum.'; RETURN;
        END IF;
        IF L_MAX_AMOUNT IS NOT NULL AND P_FT.DR_AMOUNT > L_MAX_AMOUNT THEN
            P_ERR_CODE := 'FT-015'; P_ERR_PARAMS := 'Transfer amount exceeds configured maximum.'; RETURN;
        END IF;

        IF L_DAILY_LIMIT IS NOT NULL THEN
            SELECT NVL(SUM(DR_AMOUNT), 0)
              INTO L_DAILY_TOTAL
              FROM FTTB_CONTRACT_MASTER
             WHERE DR_ACC_BRN = P_FT.DR_ACC_BRN
               AND DR_ACCOUNT = P_FT.DR_ACCOUNT
               AND BOOK_DATE >= TRUNC(NVL(P_FT.BOOK_DATE, SYSDATE))
               AND BOOK_DATE < TRUNC(NVL(P_FT.BOOK_DATE, SYSDATE)) + 1
               AND PROCESS_STATUS IN ('CAPTURED', 'AUTHORIZED', 'PROCESSED');
            IF L_DAILY_TOTAL + P_FT.DR_AMOUNT > L_DAILY_LIMIT THEN
                P_ERR_CODE := 'FT-016'; P_ERR_PARAMS := 'Daily transfer limit exceeded.'; RETURN;
            END IF;
        END IF;

        IF SPENDABLE(P_FT) < P_FT.DR_AMOUNT THEN
            P_ERR_CODE := 'FT-022'; P_ERR_PARAMS := 'Insufficient available balance in the debit account.'; RETURN;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE := 'FT-999'; P_ERR_PARAMS := SQLERRM;
    END CHECK_TRANSFER;

    --------------------------------------------------------------------------
    -- Write one event to both the event history and activity journal.
    --------------------------------------------------------------------------
    PROCEDURE LOG_EVENT(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_EVENT_CODE IN VARCHAR2,
        P_EVENT_STATUS IN VARCHAR2,
        P_USER_ID IN VARCHAR2,
        P_EVENT_DESC IN VARCHAR2,
        P_EVENT_SEQ_NO OUT NUMBER
    ) IS
    BEGIN
        SELECT NVL(MAX(EVENT_SEQ_NO), 0) + 1
          INTO P_EVENT_SEQ_NO
          FROM FTTB_CONTRACT_EVENT
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;

        INSERT INTO FTTB_CONTRACT_EVENT(
            CONTRACT_REF_NO, EVENT_SEQ_NO, EVENT_CODE, EVENT_DATE,
            EVENT_STATUS, EVENT_DESCRIPTION, MAKER_ID, MAKER_DT_STAMP
        ) VALUES(
            P_CONTRACT_REF_NO, P_EVENT_SEQ_NO, P_EVENT_CODE, SYSDATE,
            P_EVENT_STATUS, P_EVENT_DESC, P_USER_ID, SYSDATE
        );

        INSERT INTO FTTB_ACTIVITY_JOURNAL(
            ACTIVITY_ID, CONTRACT_REF_NO, BRANCH_CODE, EVENT_CODE,
            EVENT_SEQ_NO, EVENT_STATUS, EVENT_DATE, USER_ID, EVENT_DESC
        )
        SELECT FTSQ_ACTIVITY_ID.NEXTVAL, M.CONTRACT_REF_NO, M.BRANCH_CODE,
               P_EVENT_CODE, P_EVENT_SEQ_NO, 'SUCCESS', SYSDATE,
               P_USER_ID, P_EVENT_DESC
          FROM FTTB_CONTRACT_MASTER M
         WHERE M.CONTRACT_REF_NO = P_CONTRACT_REF_NO;

        UPDATE CSTB_CONTRACT
           SET LATEST_EVENT_SEQ_NO = P_EVENT_SEQ_NO
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
    END LOG_EVENT;

    --------------------------------------------------------------------------
    -- Update/insert value-dated account balance for one account.
    --------------------------------------------------------------------------
    PROCEDURE SAVE_VD_BAL(
        P_BRANCH IN VARCHAR2, P_ACCOUNT IN VARCHAR2, P_VALUE_DATE IN DATE,
        P_CCY IN VARCHAR2, P_BALANCE IN NUMBER, P_DR_TURNOVER IN NUMBER,
        P_CR_TURNOVER IN NUMBER, P_RATE IN NUMBER
    ) IS
    BEGIN
        MERGE INTO ACTB_VD_BAL T
        USING (SELECT P_BRANCH BRN, P_ACCOUNT ACC, TRUNC(P_VALUE_DATE) VAL_DT, P_CCY CCY FROM DUAL) S
           ON (T.BRN = S.BRN AND T.ACC = S.ACC AND T.VAL_DT = S.VAL_DT AND T.CCY = S.CCY)
        WHEN MATCHED THEN UPDATE SET
            T.BAL = P_BALANCE, T.DR_TUR = NVL(T.DR_TUR, 0) + P_DR_TURNOVER,
            T.CR_TUR = NVL(T.CR_TUR, 0) + P_CR_TURNOVER, T.LCY_BAL = P_BALANCE * P_RATE
        WHEN NOT MATCHED THEN INSERT(
            BRN, ACC, VAL_DT, BAL, DR_TUR, CR_TUR, CCY, LCY_BAL, HAS_TOV, IC_BAL, IC_LCY_BAL
        ) VALUES(
            P_BRANCH, P_ACCOUNT, TRUNC(P_VALUE_DATE), P_BALANCE, P_DR_TURNOVER,
            P_CR_TURNOVER, P_CCY, P_BALANCE * P_RATE, 'Y', 0, 0
        );
    END SAVE_VD_BAL;

    --------------------------------------------------------------------------
    -- Maintain one daily account-balance snapshot per account/booking date.
    --------------------------------------------------------------------------
    PROCEDURE SAVE_ACCOUNT_HISTORY(
        P_BRANCH IN VARCHAR2, P_ACCOUNT IN VARCHAR2, P_DATE IN DATE,
        P_CCY IN VARCHAR2, P_OPENING IN NUMBER, P_CLOSING IN NUMBER,
        P_AVAILABLE IN NUMBER, P_UNCOLLECTED IN NUMBER, P_BLOCKED IN NUMBER,
        P_DR_TURNOVER IN NUMBER, P_CR_TURNOVER IN NUMBER, P_RATE IN NUMBER
    ) IS
    BEGIN
        MERGE INTO ACTB_ACCBAL_HISTORY H
        USING (SELECT P_BRANCH BRANCH_CODE, P_ACCOUNT ACCOUNT, TRUNC(P_DATE) BKG_DATE FROM DUAL) S
           ON (H.BRANCH_CODE = S.BRANCH_CODE AND H.ACCOUNT = S.ACCOUNT AND H.BKG_DATE = S.BKG_DATE)
        WHEN MATCHED THEN UPDATE SET
            H.ACY_CLOSING_BAL = P_CLOSING, H.LCY_CLOSING_BAL = P_CLOSING * P_RATE,
            H.ACY_CLOSING_AVLBAL = P_AVAILABLE, H.ACY_CLOSING_UNCOLL = P_UNCOLLECTED,
            H.ACY_CLOSING_BLOCK = P_BLOCKED,
            H.ACY_DR_TUR = NVL(H.ACY_DR_TUR, 0) + P_DR_TURNOVER,
            H.LCY_DR_TUR = NVL(H.LCY_DR_TUR, 0) + P_DR_TURNOVER * P_RATE,
            H.ACY_CR_TUR = NVL(H.ACY_CR_TUR, 0) + P_CR_TURNOVER,
            H.LCY_CR_TUR = NVL(H.LCY_CR_TUR, 0) + P_CR_TURNOVER * P_RATE,
            H.ACC_CCY = P_CCY
        WHEN NOT MATCHED THEN INSERT(
            BRANCH_CODE, ACCOUNT, BKG_DATE, ACY_OPENING_BAL, LCY_OPENING_BAL,
            ACY_CLOSING_BAL, LCY_CLOSING_BAL, ACY_DR_TUR, LCY_DR_TUR,
            ACY_CR_TUR, LCY_CR_TUR, ACC_CCY, ACY_CLOSING_AVLBAL,
            ACY_CLOSING_UNCOLL, ACY_CLOSING_BLOCK
        ) VALUES(
            P_BRANCH, P_ACCOUNT, TRUNC(P_DATE), P_OPENING, P_OPENING * P_RATE,
            P_CLOSING, P_CLOSING * P_RATE, P_DR_TURNOVER, P_DR_TURNOVER * P_RATE,
            P_CR_TURNOVER, P_CR_TURNOVER * P_RATE, P_CCY, P_AVAILABLE,
            P_UNCOLLECTED, P_BLOCKED
        );
    END SAVE_ACCOUNT_HISTORY;

    --------------------------------------------------------------------------
    -- Write one customer-account entry to ACTB_DAILY_LOG.
    --------------------------------------------------------------------------
    PROCEDURE WRITE_DAILY_LOG(
        P_REF IN VARCHAR2, P_EVENT_SEQ IN NUMBER, P_ENTRY_SEQ IN NUMBER,
        P_BRANCH IN VARCHAR2, P_ACCOUNT IN VARCHAR2, P_CCY IN VARCHAR2,
        P_DRCR IN VARCHAR2, P_AMOUNT IN NUMBER, P_RATE IN NUMBER,
        P_RELATED_CUSTOMER IN VARCHAR2, P_RELATED_ACCOUNT IN VARCHAR2,
        P_VALUE_DATE IN DATE, P_USER_ID IN VARCHAR2, P_PRODUCT IN VARCHAR2,
        P_EVENT IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO ACTB_DAILY_LOG(
            MODULE, TRN_REF_NO, EVENT_SR_NO, EVENT, AC_ENTRY_SR_NO,
            AC_BRANCH, AC_NO, AC_CCY, DRCR_IND, TRN_CODE, AMOUNT_TAG,
            FCY_AMOUNT, EXCH_RATE, LCY_AMOUNT, RELATED_CUSTOMER,
            RELATED_ACCOUNT, RELATED_REFERENCE, TRN_DT, VALUE_DT,
            TXN_INIT_DATE, USER_ID, CURR_NO, AUTH_STAT, BALANCE_UPD,
            TYPE, CATEGORY, CUST_GL, ON_LINE, PRODUCT, EXTERNAL_REF_NO,
            PROCESSED_FLAG, VDBAL_UPDATE_FLAG, ENTRY_SEQ_NO
        ) VALUES(
            'FT', P_REF, P_EVENT_SEQ, P_EVENT, ACSQ_ENTRY_SR_NO.NEXTVAL,
            P_BRANCH, P_ACCOUNT, P_CCY, P_DRCR,
            CASE P_EVENT WHEN 'REVR' THEN 'REV' ELSE 'FTR' END, 'TRANSFER',
            P_AMOUNT, P_RATE, P_AMOUNT * P_RATE, P_RELATED_CUSTOMER,
            P_RELATED_ACCOUNT, P_REF, SYSDATE, TRUNC(P_VALUE_DATE),
            SYSDATE, P_USER_ID, 1, 'A', 'Y', 'U', 'C', 'A', 'Y',
            P_PRODUCT, P_REF, 'N', 'Y', P_ENTRY_SEQ
        );
    END WRITE_DAILY_LOG;

    --------------------------------------------------------------------------
    -- Update GL account balance and create the date-level GL history row.
    -- Closing balance is maintained as opening + debit - credit in this lab.
    --------------------------------------------------------------------------
    PROCEDURE UPDATE_GL_BALANCE(
        P_BRANCH IN VARCHAR2, P_GL_CODE IN VARCHAR2, P_CCY IN VARCHAR2,
        P_DATE IN DATE, P_DRCR IN VARCHAR2, P_FCY_AMOUNT IN NUMBER,
        P_LCY_AMOUNT IN NUMBER
    ) IS
        L_FIN_YEAR VARCHAR2(4) := TO_CHAR(P_DATE, 'YYYY');
        L_PERIOD   VARCHAR2(2) := TO_CHAR(P_DATE, 'MM');
        L_OPENING  NUMBER := 0;
        L_CLOSING  NUMBER := 0;
    BEGIN
        BEGIN
            SELECT CLOSING_BALANCE INTO L_OPENING
              FROM GLTB_ACCOUNT_BALANCE
             WHERE BRANCH_CODE = P_BRANCH AND GL_CODE = P_GL_CODE
               AND CURRENCY_CODE = P_CCY AND FINANCIAL_YEAR = L_FIN_YEAR
               AND PERIOD_CODE = L_PERIOD
             FOR UPDATE;
        EXCEPTION WHEN NO_DATA_FOUND THEN
            -- First posting of the period: carry the last closing balance forward.
            SELECT NVL(MAX(CLOSING_BALANCE) KEEP (DENSE_RANK LAST ORDER BY FINANCIAL_YEAR, PERIOD_CODE), 0)
              INTO L_OPENING
              FROM GLTB_ACCOUNT_BALANCE
             WHERE BRANCH_CODE = P_BRANCH AND GL_CODE = P_GL_CODE
               AND CURRENCY_CODE = P_CCY
               AND FINANCIAL_YEAR || PERIOD_CODE < L_FIN_YEAR || L_PERIOD;
            INSERT INTO GLTB_ACCOUNT_BALANCE(
                BRANCH_CODE, GL_CODE, CURRENCY_CODE, FINANCIAL_YEAR,
                PERIOD_CODE, OPENING_BALANCE, PERIOD_DEBIT, PERIOD_CREDIT,
                CLOSING_BALANCE, LAST_UPDATED
            ) VALUES(
                P_BRANCH, P_GL_CODE, P_CCY, L_FIN_YEAR, L_PERIOD,
                L_OPENING, 0, 0, L_OPENING, SYSDATE
            );
        END;

        UPDATE GLTB_ACCOUNT_BALANCE
           SET PERIOD_DEBIT = NVL(PERIOD_DEBIT, 0) + CASE WHEN P_DRCR = 'D' THEN P_FCY_AMOUNT ELSE 0 END,
               PERIOD_CREDIT = NVL(PERIOD_CREDIT, 0) + CASE WHEN P_DRCR = 'C' THEN P_FCY_AMOUNT ELSE 0 END,
               CLOSING_BALANCE = NVL(CLOSING_BALANCE, 0) + CASE WHEN P_DRCR = 'D' THEN P_FCY_AMOUNT ELSE -P_FCY_AMOUNT END,
               LAST_UPDATED = SYSDATE
         WHERE BRANCH_CODE = P_BRANCH AND GL_CODE = P_GL_CODE
           AND CURRENCY_CODE = P_CCY AND FINANCIAL_YEAR = L_FIN_YEAR
           AND PERIOD_CODE = L_PERIOD;

        SELECT CLOSING_BALANCE INTO L_CLOSING
          FROM GLTB_ACCOUNT_BALANCE
         WHERE BRANCH_CODE = P_BRANCH AND GL_CODE = P_GL_CODE
           AND CURRENCY_CODE = P_CCY AND FINANCIAL_YEAR = L_FIN_YEAR
           AND PERIOD_CODE = L_PERIOD;

        -- One history row per GL and day.
        MERGE INTO GLTB_BALANCE_HISTORY H
        USING (SELECT P_BRANCH BRANCH_CODE, P_GL_CODE GL_CODE, P_CCY CURRENCY_CODE,
                      TRUNC(P_DATE) BALANCE_DATE,
                      CASE WHEN P_DRCR = 'D' THEN P_FCY_AMOUNT ELSE 0 END DEBIT_MOVEMENT,
                      CASE WHEN P_DRCR = 'C' THEN P_FCY_AMOUNT ELSE 0 END CREDIT_MOVEMENT
                 FROM DUAL) S
           ON (H.BRANCH_CODE = S.BRANCH_CODE AND H.GL_CODE = S.GL_CODE
               AND H.CURRENCY_CODE = S.CURRENCY_CODE AND H.BALANCE_DATE = S.BALANCE_DATE)
        WHEN MATCHED THEN UPDATE SET
            H.DEBIT_MOVEMENT = H.DEBIT_MOVEMENT + S.DEBIT_MOVEMENT,
            H.CREDIT_MOVEMENT = H.CREDIT_MOVEMENT + S.CREDIT_MOVEMENT,
            H.CLOSING_BALANCE = L_CLOSING
        WHEN NOT MATCHED THEN INSERT(
            BRANCH_CODE, GL_CODE, CURRENCY_CODE, BALANCE_DATE,
            OPENING_BALANCE, DEBIT_MOVEMENT, CREDIT_MOVEMENT,
            CLOSING_BALANCE, CREATED_ON
        ) VALUES(
            S.BRANCH_CODE, S.GL_CODE, S.CURRENCY_CODE, S.BALANCE_DATE,
            L_OPENING, S.DEBIT_MOVEMENT, S.CREDIT_MOVEMENT, L_CLOSING, SYSDATE
        );
    END UPDATE_GL_BALANCE;

    --------------------------------------------------------------------------
    -- Create a balanced two-line GL journal for an internal transfer event.
    --------------------------------------------------------------------------
    PROCEDURE POST_GL(
        P_REF IN VARCHAR2, P_JOURNAL_BRANCH IN VARCHAR2,
        P_DEBIT_BRANCH IN VARCHAR2, P_CREDIT_BRANCH IN VARCHAR2, P_CCY IN VARCHAR2,
        P_AMOUNT IN NUMBER, P_RATE IN NUMBER, P_DEBIT_GL IN VARCHAR2,
        P_CREDIT_GL IN VARCHAR2, P_DR_ACCOUNT IN VARCHAR2,
        P_CR_ACCOUNT IN VARCHAR2, P_DR_CUSTOMER IN VARCHAR2,
        P_CR_CUSTOMER IN VARCHAR2, P_USER_ID IN VARCHAR2,
        P_NARRATIVE IN VARCHAR2
    ) IS
        L_JOURNAL_NO VARCHAR2(30);
        L_LCY_AMOUNT NUMBER := P_AMOUNT * P_RATE;
    BEGIN
        IF P_DEBIT_GL IS NULL OR P_CREDIT_GL IS NULL THEN
            RAISE_APPLICATION_ERROR(-20051, 'GL account mapping is missing.');
        END IF;

        L_JOURNAL_NO := 'GL' || TO_CHAR(SYSDATE, 'YYMMDD') || LPAD(FTSQ_GL_JOURNAL.NEXTVAL, 8, '0');

        INSERT INTO GLTB_JOURNAL_HEADER(
            JOURNAL_NO, BRANCH_CODE, JOURNAL_DATE, CURRENCY_CODE,
            TOTAL_DEBIT, TOTAL_CREDIT, JOURNAL_STATUS, SOURCE_CODE,
            RELATED_REF_NO, NARRATIVE, MAKER_ID, MAKER_DT_STAMP
        ) VALUES(
            L_JOURNAL_NO, P_JOURNAL_BRANCH, SYSDATE, P_CCY, P_AMOUNT, P_AMOUNT,
            'POSTED', 'FT', P_REF, P_NARRATIVE, P_USER_ID, SYSDATE
        );

        INSERT INTO GLTB_JOURNAL_DETAIL(
            JOURNAL_NO, LINE_NO, BRANCH_CODE, GL_CODE, CURRENCY_CODE,
            DR_CR, FCY_AMOUNT, LCY_AMOUNT, RELATED_ACCOUNT,
            RELATED_CUSTOMER, REFERENCE_NO, LINE_NARRATIVE
        ) VALUES(
            L_JOURNAL_NO, 1, P_DEBIT_BRANCH, P_DEBIT_GL, P_CCY, 'D',
            P_AMOUNT, L_LCY_AMOUNT, P_DR_ACCOUNT, P_DR_CUSTOMER,
            P_REF, P_NARRATIVE
        );

        INSERT INTO GLTB_JOURNAL_DETAIL(
            JOURNAL_NO, LINE_NO, BRANCH_CODE, GL_CODE, CURRENCY_CODE,
            DR_CR, FCY_AMOUNT, LCY_AMOUNT, RELATED_ACCOUNT,
            RELATED_CUSTOMER, REFERENCE_NO, LINE_NARRATIVE
        ) VALUES(
            L_JOURNAL_NO, 2, P_CREDIT_BRANCH, P_CREDIT_GL, P_CCY, 'C',
            P_AMOUNT, L_LCY_AMOUNT, P_CR_ACCOUNT, P_CR_CUSTOMER,
            P_REF, P_NARRATIVE
        );

        UPDATE_GL_BALANCE(P_DEBIT_BRANCH, P_DEBIT_GL, P_CCY, SYSDATE, 'D', P_AMOUNT, L_LCY_AMOUNT);
        UPDATE_GL_BALANCE(P_CREDIT_BRANCH, P_CREDIT_GL, P_CCY, SYSDATE, 'C', P_AMOUNT, L_LCY_AMOUNT);
    END POST_GL;

    --------------------------------------------------------------------------
    -- Load the current FTTB contract into the local work record.
    --------------------------------------------------------------------------
    PROCEDURE LOAD_TRANSFER(
        P_REF IN VARCHAR2,
        P_FT OUT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_PROCESS_STATUS OUT VARCHAR2,
        P_AUTH_STAT OUT VARCHAR2
    ) IS
    BEGIN
        SELECT 'FTDTRONL', 'PROCESS', PRODUCT, SOURCE_CODE, SOURCE_REF,
               CONTRACT_REF_NO, USER_REF_NO, BRANCH_CODE, CUSTOMER, FT_TYPE,
               DR_ACC_BRN, DR_ACCOUNT, CR_ACC_BRN, CR_ACCOUNT, DR_CCY, CR_CCY,
               DR_AMOUNT, CR_AMOUNT, EXCH_RATE, BOOK_DATE, VALUE_DATE,
               NARRATIVE, MAKER_ID, CHECKER_ID, PROCESS_STATUS, AUTH_STAT
          INTO P_FT.FUNCTION_ID, P_FT.ACTION_CODE, P_FT.PRODUCT_CODE,
               P_FT.SOURCE_CODE, P_FT.SOURCE_REF, P_FT.CONTRACT_REF_NO,
               P_FT.USER_REF_NO, P_FT.BRANCH_CODE, P_FT.CUSTOMER, P_FT.FT_TYPE,
               P_FT.DR_ACC_BRN, P_FT.DR_ACCOUNT, P_FT.CR_ACC_BRN, P_FT.CR_ACCOUNT,
               P_FT.DR_CCY, P_FT.CR_CCY, P_FT.DR_AMOUNT, P_FT.CR_AMOUNT,
               P_FT.EXCH_RATE, P_FT.BOOK_DATE, P_FT.VALUE_DATE,
               P_FT.NARRATIVE, P_FT.MAKER_ID, P_FT.CHECKER_ID,
               P_PROCESS_STATUS, P_AUTH_STAT
          FROM FTTB_CONTRACT_MASTER
         WHERE CONTRACT_REF_NO = P_REF;
    END LOAD_TRANSFER;

    --------------------------------------------------------------------------
    -- Default / validate hook.
    --------------------------------------------------------------------------
    FUNCTION FN_PRE_DEFAULT_AND_VALIDATE(
        P_FTDTRONL IN OUT NOCOPY FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_CCY VARCHAR2(3);
        L_CUSTOMER VARCHAR2(20);
    BEGIN
        P_ERR_CODE := NULL; P_ERR_PARAMS := NULL;
        P_FTDTRONL.FUNCTION_ID := 'FTDTRONL';
        P_FTDTRONL.ACTION_CODE := NVL(P_FTDTRONL.ACTION_CODE, 'NEW');
        P_FTDTRONL.BRANCH_CODE := NVL(P_FTDTRONL.BRANCH_CODE, P_FTDTRONL.DR_ACC_BRN);
        P_FTDTRONL.FT_TYPE := 'N';
        P_FTDTRONL.SOURCE_CODE := NVL(P_FTDTRONL.SOURCE_CODE, 'FT_INTERNAL');
        P_FTDTRONL.BOOK_DATE := NVL(P_FTDTRONL.BOOK_DATE, TRUNC(SYSDATE));
        P_FTDTRONL.VALUE_DATE := NVL(P_FTDTRONL.VALUE_DATE, P_FTDTRONL.BOOK_DATE);
        P_FTDTRONL.USER_REF_NO := NVL(P_FTDTRONL.USER_REF_NO, P_FTDTRONL.SOURCE_REF);
        IF P_FTDTRONL.DR_CCY IS NULL OR P_FTDTRONL.CUSTOMER IS NULL THEN
            SELECT CCY, CUST_NO INTO L_CCY, L_CUSTOMER
              FROM STTM_CUST_ACCOUNT
             WHERE BRANCH_CODE = P_FTDTRONL.DR_ACC_BRN
               AND CUST_AC_NO = P_FTDTRONL.DR_ACCOUNT;
            P_FTDTRONL.DR_CCY := NVL(P_FTDTRONL.DR_CCY, L_CCY);
            P_FTDTRONL.CUSTOMER := NVL(P_FTDTRONL.CUSTOMER, L_CUSTOMER);
        END IF;
        P_FTDTRONL.CR_CCY := NVL(P_FTDTRONL.CR_CCY, P_FTDTRONL.DR_CCY);
        P_FTDTRONL.CR_AMOUNT := NVL(P_FTDTRONL.CR_AMOUNT, P_FTDTRONL.DR_AMOUNT);
        P_FTDTRONL.EXCH_RATE := NVL(P_FTDTRONL.EXCH_RATE,
                                    LCY_RATE(P_FTDTRONL.DR_ACC_BRN, P_FTDTRONL.DR_CCY));
        CHECK_TRANSFER(P_FTDTRONL, P_ERR_CODE, P_ERR_PARAMS);
        IF P_ERR_CODE IS NULL THEN RETURN TRUE; END IF;
        RETURN FALSE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        P_ERR_CODE := 'FT-020'; P_ERR_PARAMS := 'Debit account not found for currency/customer defaulting.';
        RETURN FALSE;
    WHEN OTHERS THEN
        P_ERR_CODE := 'FT-994'; P_ERR_PARAMS := SQLERRM;
        RETURN FALSE;
    END FN_PRE_DEFAULT_AND_VALIDATE;

    --------------------------------------------------------------------------
    -- Post-default hook. Re-apply dependent defaults and revalidate.
    --------------------------------------------------------------------------
    FUNCTION FN_POST_DEFAULT_AND_VALIDATE(
        P_FTDTRONL IN OUT NOCOPY FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        P_FTDTRONL.CR_CCY := NVL(P_FTDTRONL.CR_CCY, P_FTDTRONL.DR_CCY);
        P_FTDTRONL.CR_AMOUNT := NVL(P_FTDTRONL.CR_AMOUNT, P_FTDTRONL.DR_AMOUNT);
        P_FTDTRONL.VALUE_DATE := NVL(P_FTDTRONL.VALUE_DATE, P_FTDTRONL.BOOK_DATE);
        CHECK_TRANSFER(P_FTDTRONL, P_ERR_CODE, P_ERR_PARAMS);
        IF P_ERR_CODE IS NULL THEN RETURN TRUE; END IF;
        RETURN FALSE;
    END FN_POST_DEFAULT_AND_VALIDATE;

    --------------------------------------------------------------------------
    -- Pre-upload hook. Rechecks account/product/limit and duplicate reference.
    --------------------------------------------------------------------------
    FUNCTION FN_PRE_UPLOAD_DB(
        P_SOURCE IN VARCHAR2,
        P_SOURCE_OPERATION IN VARCHAR2,
        P_FUNCTION_ID IN VARCHAR2,
        P_ACTION_CODE IN VARCHAR2,
        P_CHILD_FUNCTION IN VARCHAR2,
        P_POST_UPL_STAT IN VARCHAR2,
        P_MULTI_TRIP_ID IN VARCHAR2,
        P_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_PREV_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_WRK_FTDTRONL IN OUT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_COUNT NUMBER;
    BEGIN
        IF P_ERR_CODE IS NOT NULL THEN RETURN FALSE; END IF;
        IF P_FUNCTION_ID <> 'FTDTRONL' THEN RETURN TRUE; END IF;
        CHECK_TRANSFER(P_WRK_FTDTRONL, P_ERR_CODE, P_ERR_PARAMS);
        IF P_ERR_CODE IS NOT NULL THEN RETURN FALSE; END IF;

        SELECT COUNT(*) INTO L_COUNT
          FROM FTTB_CONTRACT_MASTER
         WHERE SOURCE_CODE = P_WRK_FTDTRONL.SOURCE_CODE
           AND SOURCE_REF = P_WRK_FTDTRONL.SOURCE_REF;
        IF L_COUNT > 0 THEN
            P_ERR_CODE := 'FT-017'; P_ERR_PARAMS := 'Source reference already exists.';
            RETURN FALSE;
        END IF;
        RETURN TRUE;
    EXCEPTION WHEN OTHERS THEN
        P_ERR_CODE := 'FT-998'; P_ERR_PARAMS := SQLERRM;
        RETURN FALSE;
    END FN_PRE_UPLOAD_DB;

    --------------------------------------------------------------------------
    -- Post-upload hook. Record SAVE in event history and activity journal.
    --------------------------------------------------------------------------
    FUNCTION FN_POST_UPLOAD_DB(
        P_SOURCE IN VARCHAR2,
        P_SOURCE_OPERATION IN VARCHAR2,
        P_FUNCTION_ID IN VARCHAR2,
        P_ACTION_CODE IN VARCHAR2,
        P_CHILD_FUNCTION IN VARCHAR2,
        P_POST_UPL_STAT IN VARCHAR2,
        P_MULTI_TRIP_ID IN VARCHAR2,
        P_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_PREV_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_WRK_FTDTRONL IN OUT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_EVENT_SEQ NUMBER;
    BEGIN
        IF P_ERR_CODE IS NOT NULL THEN RETURN FALSE; END IF;
        IF P_FUNCTION_ID <> 'FTDTRONL' THEN RETURN TRUE; END IF;
        LOG_EVENT(P_WRK_FTDTRONL.CONTRACT_REF_NO, 'SAVE', 'PROCESSED',
                  P_WRK_FTDTRONL.MAKER_ID, 'Internal FT saved as unauthorized.', L_EVENT_SEQ);
        RETURN TRUE;
    EXCEPTION WHEN OTHERS THEN
        P_ERR_CODE := 'FT-997'; P_ERR_PARAMS := SQLERRM;
        RETURN FALSE;
    END FN_POST_UPLOAD_DB;

    --------------------------------------------------------------------------
    -- Pre-process hook. Only authorized, unprocessed contracts may post.
    --------------------------------------------------------------------------
    FUNCTION FN_PRE_PROCESS(
        P_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_PROCESS_STATUS VARCHAR2(10);
        L_AUTH_STAT VARCHAR2(1);
    BEGIN
        P_ERR_CODE := NULL; P_ERR_PARAMS := NULL;
        SELECT PROCESS_STATUS, AUTH_STAT INTO L_PROCESS_STATUS, L_AUTH_STAT
          FROM FTTB_CONTRACT_MASTER
         WHERE CONTRACT_REF_NO = P_FTDTRONL.CONTRACT_REF_NO;
        IF L_AUTH_STAT <> 'A' OR L_PROCESS_STATUS <> 'AUTHORIZED' THEN
            P_ERR_CODE := 'FT-018'; P_ERR_PARAMS := 'Contract is not authorized or is already processed.';
            RETURN FALSE;
        END IF;
        RETURN TRUE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        P_ERR_CODE := 'FT-019'; P_ERR_PARAMS := 'FT contract does not exist.'; RETURN FALSE;
        WHEN OTHERS THEN
            P_ERR_CODE := 'FT-996'; P_ERR_PARAMS := SQLERRM; RETURN FALSE;
    END FN_PRE_PROCESS;

    --------------------------------------------------------------------------
    -- Create unauthorized internal transfer contract.
    --------------------------------------------------------------------------
    PROCEDURE CREATE_TRANSFER(
        P_FTDTRONL IN OUT NOCOPY FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) IS
        L_PREV FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_ORIGINAL FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_CCY VARCHAR2(3);
        L_DR_CUSTOMER VARCHAR2(20);
        L_CR_CUSTOMER VARCHAR2(20);
        L_DR_NAME VARCHAR2(200);
        L_CR_NAME VARCHAR2(200);
        L_AVAILABLE NUMBER;
        L_DR_GL VARCHAR2(30);
        L_DR_CR_GL VARCHAR2(30);
        L_CR_DR_GL VARCHAR2(30);
        L_CR_GL VARCHAR2(30);
    BEGIN
        SAVEPOINT SP_FT_CREATE;
        P_ERR_CODE := NULL; P_ERR_PARAMS := NULL;
        LOCK_ACCOUNTS(P_FTDTRONL);

        IF P_FTDTRONL.CONTRACT_REF_NO IS NULL THEN
            P_FTDTRONL.CONTRACT_REF_NO := 'FT' || TO_CHAR(SYSDATE, 'YYMMDD') ||
                                          LPAD(FTSQ_CONTRACT_REF.NEXTVAL, 8, '0');
        END IF;
        P_FTDTRONL.SOURCE_REF := NVL(P_FTDTRONL.SOURCE_REF, P_FTDTRONL.CONTRACT_REF_NO);
        P_FTDTRONL.USER_REF_NO := NVL(P_FTDTRONL.USER_REF_NO, P_FTDTRONL.SOURCE_REF);
        P_FTDTRONL.ACTION_CODE := 'NEW';

        IF NOT FN_PRE_DEFAULT_AND_VALIDATE(P_FTDTRONL, P_ERR_CODE, P_ERR_PARAMS) THEN
            RAISE_APPLICATION_ERROR(-20001, P_ERR_CODE || ': ' || P_ERR_PARAMS);
        END IF;
        IF NOT FN_POST_DEFAULT_AND_VALIDATE(P_FTDTRONL, P_ERR_CODE, P_ERR_PARAMS) THEN
            RAISE_APPLICATION_ERROR(-20002, P_ERR_CODE || ': ' || P_ERR_PARAMS);
        END IF;

        CHECK_ACCOUNT(P_FTDTRONL.DR_ACC_BRN, P_FTDTRONL.DR_ACCOUNT, 'Y', L_CCY,
                      L_DR_CUSTOMER, L_DR_NAME, L_AVAILABLE, L_DR_GL, L_DR_CR_GL,
                      P_ERR_CODE, P_ERR_PARAMS);
        IF P_ERR_CODE IS NOT NULL THEN RAISE_APPLICATION_ERROR(-20003, P_ERR_PARAMS); END IF;
        CHECK_ACCOUNT(P_FTDTRONL.CR_ACC_BRN, P_FTDTRONL.CR_ACCOUNT, 'N', L_CCY,
                      L_CR_CUSTOMER, L_CR_NAME, L_AVAILABLE, L_CR_DR_GL, L_CR_GL,
                      P_ERR_CODE, P_ERR_PARAMS);
        IF P_ERR_CODE IS NOT NULL THEN RAISE_APPLICATION_ERROR(-20004, P_ERR_PARAMS); END IF;

        P_FTDTRONL.CUSTOMER := L_DR_CUSTOMER;
        L_ORIGINAL := P_FTDTRONL;
        IF NOT FN_PRE_UPLOAD_DB('ONLINE', 'NEW', 'FTDTRONL', 'NEW', NULL, NULL,
                                NULL, L_ORIGINAL, L_PREV, P_FTDTRONL,
                                P_ERR_CODE, P_ERR_PARAMS) THEN
            RAISE_APPLICATION_ERROR(-20005, P_ERR_CODE || ': ' || P_ERR_PARAMS);
        END IF;

        INSERT INTO CSTB_CONTRACT(
            FUND_REF_NO, CONTRACT_REF_NO, BOOK_DATE, SERIAL_NO,
            LATEST_EVENT_SEQ_NO, USER_REF_NO, LATEST_VERSION_NO,
            BRANCH, PRODUCT_CODE, MODULE_CODE, COUNTERPARTY,
            CONTRACT_CCY, CONTRACT_AMOUNT, VALUE_DATE, CONTRACT_STATUS,
            REMARKS, RECORD_STAT, AUTH_STAT, MOD_NO, MAKER_ID,
            MAKER_DT_STAMP, ONCE_AUTH
        ) VALUES(
            P_FTDTRONL.CONTRACT_REF_NO, P_FTDTRONL.CONTRACT_REF_NO,
            P_FTDTRONL.BOOK_DATE, 1, 0, P_FTDTRONL.USER_REF_NO, 1,
            P_FTDTRONL.BRANCH_CODE, P_FTDTRONL.PRODUCT_CODE, 'FT',
            P_FTDTRONL.CUSTOMER, P_FTDTRONL.DR_CCY, P_FTDTRONL.DR_AMOUNT,
            P_FTDTRONL.VALUE_DATE, 'U', P_FTDTRONL.NARRATIVE,
            'O', 'U', 1, P_FTDTRONL.MAKER_ID, SYSDATE, 'N'
        );

        INSERT INTO FTTB_CONTRACT_MASTER(
            CONTRACT_REF_NO, BRANCH_CODE, PRODUCT, USER_REF_NO,
            SOURCE_CODE, SOURCE_REF, FT_TYPE, CUSTOMER,
            DR_ACC_BRN, DR_ACCOUNT, CR_ACC_BRN, CR_ACCOUNT,
            DR_CCY, CR_CCY, DR_AMOUNT, CR_AMOUNT, EXCH_RATE,
            CHARGE_AMOUNT, BOOK_DATE, VALUE_DATE, NARRATIVE,
            PROCESS_STATUS, RECORD_STAT, AUTH_STAT, VERSION_NO,
            MAKER_ID, MAKER_DT_STAMP, ONCE_AUTH
        ) VALUES(
            P_FTDTRONL.CONTRACT_REF_NO, P_FTDTRONL.BRANCH_CODE,
            P_FTDTRONL.PRODUCT_CODE, P_FTDTRONL.USER_REF_NO,
            P_FTDTRONL.SOURCE_CODE, P_FTDTRONL.SOURCE_REF, 'N',
            P_FTDTRONL.CUSTOMER, P_FTDTRONL.DR_ACC_BRN, P_FTDTRONL.DR_ACCOUNT,
            P_FTDTRONL.CR_ACC_BRN, P_FTDTRONL.CR_ACCOUNT,
            P_FTDTRONL.DR_CCY, P_FTDTRONL.CR_CCY, P_FTDTRONL.DR_AMOUNT,
            P_FTDTRONL.CR_AMOUNT, P_FTDTRONL.EXCH_RATE, 0,
            P_FTDTRONL.BOOK_DATE, P_FTDTRONL.VALUE_DATE,
            P_FTDTRONL.NARRATIVE, 'CAPTURED', 'O', 'U', 1,
            P_FTDTRONL.MAKER_ID, SYSDATE, 'N'
        );

        INSERT INTO FTTB_CONTRACT_DETAILS(
            CONTRACT_REF_NO, BRANCH_CODE, PRODUCT_CODE, CURRENCY_CODE,
            CONTRACT_AMOUNT, VALUE_DATE, DEBIT_ACCOUNT, CREDIT_ACCOUNT,
            CONTRACT_STATUS, NARRATIVE, MAKER_ID, MAKER_DT_STAMP
        ) VALUES(
            P_FTDTRONL.CONTRACT_REF_NO, P_FTDTRONL.BRANCH_CODE,
            P_FTDTRONL.PRODUCT_CODE, P_FTDTRONL.DR_CCY,
            P_FTDTRONL.DR_AMOUNT, P_FTDTRONL.VALUE_DATE,
            P_FTDTRONL.DR_ACCOUNT, P_FTDTRONL.CR_ACCOUNT,
            'PENDING', P_FTDTRONL.NARRATIVE, P_FTDTRONL.MAKER_ID, SYSDATE
        );

        INSERT INTO FTTB_CONTRACT_PARTY(
            CONTRACT_REF_NO, PARTY_SEQ_NO, PARTY_TYPE, CUSTOMER_NO,
            PARTY_NAME, ACCOUNT_NO, BRANCH_CODE, PARTY_ROLE,
            RECORD_STAT, MAKER_ID, MAKER_DT_STAMP
        ) VALUES(
            P_FTDTRONL.CONTRACT_REF_NO, 1, 'O', L_DR_CUSTOMER,
            L_DR_NAME, P_FTDTRONL.DR_ACCOUNT, P_FTDTRONL.DR_ACC_BRN,
            'DEBIT', 'O', P_FTDTRONL.MAKER_ID, SYSDATE
        );

        INSERT INTO FTTB_CONTRACT_PARTY(
            CONTRACT_REF_NO, PARTY_SEQ_NO, PARTY_TYPE, CUSTOMER_NO,
            PARTY_NAME, ACCOUNT_NO, BRANCH_CODE, PARTY_ROLE,
            RECORD_STAT, MAKER_ID, MAKER_DT_STAMP
        ) VALUES(
            P_FTDTRONL.CONTRACT_REF_NO, 2, 'B', L_CR_CUSTOMER,
            L_CR_NAME, P_FTDTRONL.CR_ACCOUNT, P_FTDTRONL.CR_ACC_BRN,
            'CREDIT', 'O', P_FTDTRONL.MAKER_ID, SYSDATE
        );

        CHANGE_HOLD(P_FTDTRONL, 1);

        L_ORIGINAL := P_FTDTRONL;
        IF NOT FN_POST_UPLOAD_DB('ONLINE', 'NEW', 'FTDTRONL', 'NEW', NULL,
                                 'SUCCESS', NULL, L_ORIGINAL, L_PREV,
                                 P_FTDTRONL, P_ERR_CODE, P_ERR_PARAMS) THEN
            RAISE_APPLICATION_ERROR(-20006, P_ERR_CODE || ': ' || P_ERR_PARAMS);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        ROLLBACK TO SP_FT_CREATE;
        P_ERR_CODE := NVL(P_ERR_CODE, 'FT-995');
        P_ERR_PARAMS := SQLERRM;
    END CREATE_TRANSFER;

    --------------------------------------------------------------------------
    -- Maker/checker authorization. Maker cannot authorize own transaction.
    --------------------------------------------------------------------------
    PROCEDURE AUTHORIZE_TRANSFER(P_CONTRACT_REF_NO IN VARCHAR2, P_CHECKER_ID IN VARCHAR2) IS
        L_MAKER_ID VARCHAR2(30);
        L_PROCESS_STATUS VARCHAR2(10);
        L_AUTH_STAT VARCHAR2(1);
        L_EVENT_SEQ NUMBER;
    BEGIN
        SAVEPOINT SP_FT_AUTH;
        SELECT MAKER_ID, PROCESS_STATUS, AUTH_STAT
          INTO L_MAKER_ID, L_PROCESS_STATUS, L_AUTH_STAT
          FROM FTTB_CONTRACT_MASTER
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO
         FOR UPDATE;
        IF L_AUTH_STAT <> 'U' OR L_PROCESS_STATUS <> 'CAPTURED' THEN
            RAISE_APPLICATION_ERROR(-20011, 'FT-024: Only unauthorized FT contracts can be authorized.');
        END IF;
        IF P_CHECKER_ID IS NULL OR P_CHECKER_ID = L_MAKER_ID THEN
            RAISE_APPLICATION_ERROR(-20012, 'FT-025: Checker must be different from maker.');
        END IF;

        UPDATE FTTB_CONTRACT_MASTER
           SET AUTH_STAT = 'A', PROCESS_STATUS = 'AUTHORIZED', CHECKER_ID = P_CHECKER_ID,
               CHECKER_DT_STAMP = SYSDATE, ONCE_AUTH = 'Y', VERSION_NO = NVL(VERSION_NO, 0) + 1
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        UPDATE FTTB_CONTRACT_DETAILS
           SET CONTRACT_STATUS = 'AUTHORIZED', CHECKER_ID = P_CHECKER_ID, CHECKER_DT_STAMP = SYSDATE
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        UPDATE CSTB_CONTRACT
           SET AUTH_STAT = 'A', CONTRACT_STATUS = 'A', CHECKER_ID = P_CHECKER_ID,
               CHECKER_DT_STAMP = SYSDATE, ONCE_AUTH = 'Y', MOD_NO = NVL(MOD_NO, 0) + 1
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;

        LOG_EVENT(P_CONTRACT_REF_NO, 'AUTH', 'PROCESSED', P_CHECKER_ID,
                  'Internal FT authorized.', L_EVENT_SEQ);
    EXCEPTION WHEN OTHERS THEN
        ROLLBACK TO SP_FT_AUTH;
        RAISE;
    END AUTHORIZE_TRANSFER;

    --------------------------------------------------------------------------
    -- Post LIQD or REVR accounting. All account and GL postings are simulated
    -- here for this standalone lab; standard FLEXCUBE processing owns these
    -- operations in a real FLEXCUBE installation.
    --------------------------------------------------------------------------
    PROCEDURE POST_EVENT(P_CONTRACT_REF_NO IN VARCHAR2, P_USER_ID IN VARCHAR2, P_EVENT IN VARCHAR2) IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_PROCESS_STATUS VARCHAR2(10);
        L_AUTH_STAT VARCHAR2(1);
        L_DR_CCY VARCHAR2(3);
        L_CR_CCY VARCHAR2(3);
        L_DR_CUSTOMER VARCHAR2(20);
        L_CR_CUSTOMER VARCHAR2(20);
        L_DR_GL VARCHAR2(30);
        L_DR_CR_GL VARCHAR2(30);
        L_CR_DR_GL VARCHAR2(30);
        L_CR_GL VARCHAR2(30);
        L_DR_BAL NUMBER;
        L_CR_BAL NUMBER;
        L_DR_AVAIL NUMBER;
        L_CR_AVAIL NUMBER;
        L_DR_UNCOL NUMBER;
        L_CR_UNCOL NUMBER;
        L_DR_BLOCK NUMBER;
        L_CR_BLOCK NUMBER;
        L_DR_NEW NUMBER;
        L_CR_NEW NUMBER;
        L_DR_AVAIL_NEW NUMBER;
        L_CR_AVAIL_NEW NUMBER;
        L_DR_TUR NUMBER := 0;
        L_CR_TUR NUMBER := 0;
        L_DR_GL_POST VARCHAR2(30);
        L_CR_GL_POST VARCHAR2(30);
        L_EVENT_SEQ NUMBER;
        L_SEQ NUMBER;
        L_DR_NAME VARCHAR2(200);
        L_CR_NAME VARCHAR2(200);
        L_DR_CLASS STTM_CUST_ACCOUNT.ACCOUNT_CLASS%TYPE;
        L_CR_CLASS STTM_CUST_ACCOUNT.ACCOUNT_CLASS%TYPE;
        L_ERR_CODE VARCHAR2(30);
        L_ERR_PARAMS VARCHAR2(4000);
    BEGIN
        SAVEPOINT SP_FT_POST;
        LOAD_TRANSFER(P_CONTRACT_REF_NO, L_FT, L_PROCESS_STATUS, L_AUTH_STAT);
        SELECT PROCESS_STATUS, AUTH_STAT INTO L_PROCESS_STATUS, L_AUTH_STAT
          FROM FTTB_CONTRACT_MASTER
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO
         FOR UPDATE;
        IF L_AUTH_STAT <> 'A' THEN RAISE_APPLICATION_ERROR(-20021, 'FT is not authorized.'); END IF;
        IF P_EVENT = 'LIQD' AND L_PROCESS_STATUS <> 'AUTHORIZED' THEN
            RAISE_APPLICATION_ERROR(-20022, 'FT is not awaiting processing.');
        ELSIF P_EVENT = 'REVR' AND L_PROCESS_STATUS <> 'PROCESSED' THEN
            RAISE_APPLICATION_ERROR(-20023, 'Only processed FT can be reversed.');
        END IF;

        LOCK_ACCOUNTS(L_FT);

        -- The accounts may have changed since the transfer was entered.
        IF P_EVENT = 'LIQD' THEN
            CHECK_ACCOUNT(L_FT.DR_ACC_BRN, L_FT.DR_ACCOUNT, 'Y', L_DR_CCY, L_DR_CUSTOMER,
                          L_DR_NAME, L_DR_AVAIL, L_DR_GL, L_DR_CR_GL, L_ERR_CODE, L_ERR_PARAMS);
            IF L_ERR_CODE IS NULL THEN
                CHECK_ACCOUNT(L_FT.CR_ACC_BRN, L_FT.CR_ACCOUNT, 'N', L_CR_CCY, L_CR_CUSTOMER,
                              L_CR_NAME, L_CR_AVAIL, L_CR_DR_GL, L_CR_GL, L_ERR_CODE, L_ERR_PARAMS);
            END IF;
            IF L_ERR_CODE IS NOT NULL THEN
                RAISE_APPLICATION_ERROR(-20027, L_ERR_CODE || ': ' || L_ERR_PARAMS);
            END IF;
        END IF;

        -- Debit account row.
        SELECT CCY, CUST_NO, NVL(ACY_CURR_BALANCE, 0),
               NVL(ACY_AVL_BAL, ACY_CURR_BALANCE), NVL(ACY_UNCOLLECTED, 0),
               NVL(ACY_BLOCKED_AMOUNT, 0), DR_GL, CR_GL, ACCOUNT_CLASS
          INTO L_DR_CCY, L_DR_CUSTOMER, L_DR_BAL, L_DR_AVAIL,
               L_DR_UNCOL, L_DR_BLOCK, L_DR_GL, L_DR_CR_GL, L_DR_CLASS
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = L_FT.DR_ACC_BRN AND CUST_AC_NO = L_FT.DR_ACCOUNT
         FOR UPDATE;

        -- Credit account row.
        SELECT CCY, CUST_NO, NVL(ACY_CURR_BALANCE, 0),
               NVL(ACY_AVL_BAL, ACY_CURR_BALANCE), NVL(ACY_UNCOLLECTED, 0),
               NVL(ACY_BLOCKED_AMOUNT, 0), DR_GL, CR_GL, ACCOUNT_CLASS
          INTO L_CR_CCY, L_CR_CUSTOMER, L_CR_BAL, L_CR_AVAIL,
               L_CR_UNCOL, L_CR_BLOCK, L_CR_DR_GL, L_CR_GL, L_CR_CLASS
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = L_FT.CR_ACC_BRN AND CUST_AC_NO = L_FT.CR_ACCOUNT
         FOR UPDATE;

        L_DR_GL    := DEPOSIT_GL(L_FT.DR_ACC_BRN, L_DR_CCY, L_DR_CLASS, L_DR_GL, 'D');
        L_DR_CR_GL := DEPOSIT_GL(L_FT.DR_ACC_BRN, L_DR_CCY, L_DR_CLASS, L_DR_CR_GL, 'C');
        L_CR_DR_GL := DEPOSIT_GL(L_FT.CR_ACC_BRN, L_CR_CCY, L_CR_CLASS, L_CR_DR_GL, 'D');
        L_CR_GL    := DEPOSIT_GL(L_FT.CR_ACC_BRN, L_CR_CCY, L_CR_CLASS, L_CR_GL, 'C');

        IF L_DR_CCY <> L_CR_CCY OR L_DR_CCY <> L_FT.DR_CCY THEN
            RAISE_APPLICATION_ERROR(-20024, 'FT-006: Account currency changed after FT creation.');
        END IF;

        IF P_EVENT = 'LIQD' THEN
            CHANGE_HOLD(L_FT, -1);
            IF SPENDABLE(L_FT) < L_FT.DR_AMOUNT THEN
                RAISE_APPLICATION_ERROR(-20025, 'FT-022: Insufficient available balance in the debit account.');
            END IF;
            L_DR_NEW := L_DR_BAL - L_FT.DR_AMOUNT;
            L_CR_NEW := L_CR_BAL + L_FT.CR_AMOUNT;
            L_DR_AVAIL_NEW := L_DR_AVAIL - L_FT.DR_AMOUNT;
            L_CR_AVAIL_NEW := L_CR_AVAIL + L_FT.CR_AMOUNT;
            L_DR_TUR := L_FT.DR_AMOUNT;
            L_DR_GL_POST := L_DR_GL;
            L_CR_GL_POST := L_CR_GL;
        ELSE
            IF L_CR_AVAIL < L_FT.CR_AMOUNT THEN
                RAISE_APPLICATION_ERROR(-20026, 'Insufficient balance in credit account to reverse transfer.');
            END IF;
            L_DR_NEW := L_DR_BAL + L_FT.DR_AMOUNT;
            L_CR_NEW := L_CR_BAL - L_FT.CR_AMOUNT;
            L_DR_AVAIL_NEW := L_DR_AVAIL + L_FT.DR_AMOUNT;
            L_CR_AVAIL_NEW := L_CR_AVAIL - L_FT.CR_AMOUNT;
            L_CR_TUR := L_FT.CR_AMOUNT;
            L_DR_GL_POST := L_CR_DR_GL;
            L_CR_GL_POST := L_DR_CR_GL;
        END IF;

        UPDATE STTM_CUST_ACCOUNT
           SET ACY_CURR_BALANCE = L_DR_NEW, ACY_AVL_BAL = L_DR_AVAIL_NEW,
               LCY_CURR_BALANCE = L_DR_NEW * L_FT.EXCH_RATE,
               LCY_TODAY_TOVER_DR = NVL(LCY_TODAY_TOVER_DR, 0) + L_DR_TUR * L_FT.EXCH_RATE,
               LCY_TODAY_TOVER_CR = NVL(LCY_TODAY_TOVER_CR, 0) + L_CR_TUR * L_FT.EXCH_RATE,
               ACY_TODAY_TOVER_DR = NVL(ACY_TODAY_TOVER_DR, 0) + L_DR_TUR,
               ACY_TODAY_TOVER_CR = NVL(ACY_TODAY_TOVER_CR, 0) + L_CR_TUR
         WHERE BRANCH_CODE = L_FT.DR_ACC_BRN AND CUST_AC_NO = L_FT.DR_ACCOUNT;

        UPDATE STTM_CUST_ACCOUNT
           SET ACY_CURR_BALANCE = L_CR_NEW, ACY_AVL_BAL = L_CR_AVAIL_NEW,
               LCY_CURR_BALANCE = L_CR_NEW * L_FT.EXCH_RATE,
               LCY_TODAY_TOVER_DR = NVL(LCY_TODAY_TOVER_DR, 0) +
                   CASE WHEN P_EVENT = 'REVR' THEN L_FT.CR_AMOUNT * L_FT.EXCH_RATE ELSE 0 END,
               LCY_TODAY_TOVER_CR = NVL(LCY_TODAY_TOVER_CR, 0) +
                   CASE WHEN P_EVENT = 'LIQD' THEN L_FT.CR_AMOUNT * L_FT.EXCH_RATE ELSE 0 END,
               ACY_TODAY_TOVER_DR = NVL(ACY_TODAY_TOVER_DR, 0) +
                   CASE WHEN P_EVENT = 'REVR' THEN L_FT.CR_AMOUNT ELSE 0 END,
               ACY_TODAY_TOVER_CR = NVL(ACY_TODAY_TOVER_CR, 0) +
                   CASE WHEN P_EVENT = 'LIQD' THEN L_FT.CR_AMOUNT ELSE 0 END
         WHERE BRANCH_CODE = L_FT.CR_ACC_BRN AND CUST_AC_NO = L_FT.CR_ACCOUNT;

        SELECT NVL(ACY_UNCOLLECTED, 0), NVL(ACY_BLOCKED_AMOUNT, 0)
          INTO L_DR_UNCOL, L_DR_BLOCK FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = L_FT.DR_ACC_BRN AND CUST_AC_NO = L_FT.DR_ACCOUNT;
        SELECT NVL(ACY_UNCOLLECTED, 0), NVL(ACY_BLOCKED_AMOUNT, 0)
          INTO L_CR_UNCOL, L_CR_BLOCK FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = L_FT.CR_ACC_BRN AND CUST_AC_NO = L_FT.CR_ACCOUNT;

        IF P_EVENT = 'LIQD' THEN
            LOG_EVENT(P_CONTRACT_REF_NO, 'INIT', 'PROCESSED', P_USER_ID, 'FT initiation event.', L_SEQ);
        END IF;
        LOG_EVENT(P_CONTRACT_REF_NO, P_EVENT, 'PROCESSED', P_USER_ID,
                  CASE P_EVENT WHEN 'LIQD' THEN 'FT liquidation posted.' ELSE 'FT reversal posted.' END,
                  L_EVENT_SEQ);

        IF P_EVENT = 'LIQD' THEN
            WRITE_DAILY_LOG(P_CONTRACT_REF_NO, L_EVENT_SEQ, 1, L_FT.DR_ACC_BRN,
                L_FT.DR_ACCOUNT, L_FT.DR_CCY, 'D', L_FT.DR_AMOUNT, L_FT.EXCH_RATE,
                L_CR_CUSTOMER, L_FT.CR_ACCOUNT, L_FT.VALUE_DATE, P_USER_ID,
                L_FT.PRODUCT_CODE, P_EVENT);
            WRITE_DAILY_LOG(P_CONTRACT_REF_NO, L_EVENT_SEQ, 2, L_FT.CR_ACC_BRN,
                L_FT.CR_ACCOUNT, L_FT.CR_CCY, 'C', L_FT.CR_AMOUNT, L_FT.EXCH_RATE,
                L_DR_CUSTOMER, L_FT.DR_ACCOUNT, L_FT.VALUE_DATE, P_USER_ID,
                L_FT.PRODUCT_CODE, P_EVENT);
            SAVE_VD_BAL(L_FT.DR_ACC_BRN, L_FT.DR_ACCOUNT, L_FT.VALUE_DATE, L_FT.DR_CCY,
                        L_DR_NEW, L_FT.DR_AMOUNT, 0, L_FT.EXCH_RATE);
            SAVE_VD_BAL(L_FT.CR_ACC_BRN, L_FT.CR_ACCOUNT, L_FT.VALUE_DATE, L_FT.CR_CCY,
                        L_CR_NEW, 0, L_FT.CR_AMOUNT, L_FT.EXCH_RATE);
            SAVE_ACCOUNT_HISTORY(L_FT.DR_ACC_BRN, L_FT.DR_ACCOUNT, L_FT.BOOK_DATE,
                L_FT.DR_CCY, L_DR_BAL, L_DR_NEW, L_DR_AVAIL_NEW, L_DR_UNCOL, L_DR_BLOCK,
                L_FT.DR_AMOUNT, 0, L_FT.EXCH_RATE);
            SAVE_ACCOUNT_HISTORY(L_FT.CR_ACC_BRN, L_FT.CR_ACCOUNT, L_FT.BOOK_DATE,
                L_FT.CR_CCY, L_CR_BAL, L_CR_NEW, L_CR_AVAIL_NEW, L_CR_UNCOL, L_CR_BLOCK,
                0, L_FT.CR_AMOUNT, L_FT.EXCH_RATE);
            POST_GL(P_CONTRACT_REF_NO, L_FT.BRANCH_CODE, L_FT.DR_ACC_BRN, L_FT.CR_ACC_BRN, L_FT.DR_CCY,
                L_FT.DR_AMOUNT, L_FT.EXCH_RATE, L_DR_GL_POST, L_CR_GL_POST,
                L_FT.DR_ACCOUNT, L_FT.CR_ACCOUNT, L_DR_CUSTOMER, L_CR_CUSTOMER,
                P_USER_ID, L_FT.NARRATIVE);
        ELSE
            WRITE_DAILY_LOG(P_CONTRACT_REF_NO, L_EVENT_SEQ, 1, L_FT.CR_ACC_BRN,
                L_FT.CR_ACCOUNT, L_FT.CR_CCY, 'D', L_FT.CR_AMOUNT, L_FT.EXCH_RATE,
                L_DR_CUSTOMER, L_FT.DR_ACCOUNT, L_FT.VALUE_DATE, P_USER_ID,
                L_FT.PRODUCT_CODE, P_EVENT);
            WRITE_DAILY_LOG(P_CONTRACT_REF_NO, L_EVENT_SEQ, 2, L_FT.DR_ACC_BRN,
                L_FT.DR_ACCOUNT, L_FT.DR_CCY, 'C', L_FT.DR_AMOUNT, L_FT.EXCH_RATE,
                L_CR_CUSTOMER, L_FT.CR_ACCOUNT, L_FT.VALUE_DATE, P_USER_ID,
                L_FT.PRODUCT_CODE, P_EVENT);
            SAVE_VD_BAL(L_FT.DR_ACC_BRN, L_FT.DR_ACCOUNT, L_FT.VALUE_DATE, L_FT.DR_CCY,
                        L_DR_NEW, 0, L_FT.DR_AMOUNT, L_FT.EXCH_RATE);
            SAVE_VD_BAL(L_FT.CR_ACC_BRN, L_FT.CR_ACCOUNT, L_FT.VALUE_DATE, L_FT.CR_CCY,
                        L_CR_NEW, L_FT.CR_AMOUNT, 0, L_FT.EXCH_RATE);
            SAVE_ACCOUNT_HISTORY(L_FT.DR_ACC_BRN, L_FT.DR_ACCOUNT, L_FT.BOOK_DATE,
                L_FT.DR_CCY, L_DR_BAL, L_DR_NEW, L_DR_AVAIL_NEW, L_DR_UNCOL, L_DR_BLOCK,
                0, L_FT.DR_AMOUNT, L_FT.EXCH_RATE);
            SAVE_ACCOUNT_HISTORY(L_FT.CR_ACC_BRN, L_FT.CR_ACCOUNT, L_FT.BOOK_DATE,
                L_FT.CR_CCY, L_CR_BAL, L_CR_NEW, L_CR_AVAIL_NEW, L_CR_UNCOL, L_CR_BLOCK,
                L_FT.CR_AMOUNT, 0, L_FT.EXCH_RATE);
            POST_GL(P_CONTRACT_REF_NO, L_FT.BRANCH_CODE, L_FT.CR_ACC_BRN, L_FT.DR_ACC_BRN, L_FT.DR_CCY,
                L_FT.DR_AMOUNT, L_FT.EXCH_RATE, L_DR_GL_POST, L_CR_GL_POST,
                L_FT.CR_ACCOUNT, L_FT.DR_ACCOUNT, L_CR_CUSTOMER, L_DR_CUSTOMER,
                P_USER_ID, 'REVERSAL: ' || L_FT.NARRATIVE);
        END IF;

        -- Customer debit/credit advice. No clearing queue is used for internal FT.
        INSERT INTO FTTB_ADVICE(
            ADVICE_ID, CONTRACT_REF_NO, EVENT_SEQ_NO, ADVICE_TYPE,
            RECIPIENT_TYPE, RECIPIENT_ID, DELIVERY_CHANNEL,
            ADVICE_CONTENT, ADVICE_STATUS, CREATED_ON
        ) VALUES(
            FTSQ_ADVICE_ID.NEXTVAL, P_CONTRACT_REF_NO, L_EVENT_SEQ,
            CASE P_EVENT WHEN 'LIQD' THEN 'DEBIT' ELSE 'REV_CREDIT' END,
            'C', CASE P_EVENT WHEN 'LIQD' THEN L_DR_CUSTOMER ELSE L_DR_CUSTOMER END,
            'API', 'Internal FT ' || P_EVENT || ' ' || P_CONTRACT_REF_NO,
            'PENDING', SYSDATE
        );
        INSERT INTO FTTB_ADVICE(
            ADVICE_ID, CONTRACT_REF_NO, EVENT_SEQ_NO, ADVICE_TYPE,
            RECIPIENT_TYPE, RECIPIENT_ID, DELIVERY_CHANNEL,
            ADVICE_CONTENT, ADVICE_STATUS, CREATED_ON
        ) VALUES(
            FTSQ_ADVICE_ID.NEXTVAL, P_CONTRACT_REF_NO, L_EVENT_SEQ,
            CASE P_EVENT WHEN 'LIQD' THEN 'CREDIT' ELSE 'REV_DEBIT' END,
            'C', L_CR_CUSTOMER, 'API',
            'Internal FT ' || P_EVENT || ' ' || P_CONTRACT_REF_NO,
            'PENDING', SYSDATE
        );

        UPDATE FTTB_CONTRACT_MASTER
           SET PROCESS_STATUS = CASE P_EVENT WHEN 'LIQD' THEN 'PROCESSED' ELSE 'REVERSED' END
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        UPDATE FTTB_CONTRACT_DETAILS
           SET CONTRACT_STATUS = CASE P_EVENT WHEN 'LIQD' THEN 'SETTLED' ELSE 'REVERSED' END
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        UPDATE CSTB_CONTRACT
           SET CONTRACT_STATUS = CASE P_EVENT WHEN 'LIQD' THEN 'P' ELSE 'R' END
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
    EXCEPTION WHEN OTHERS THEN
        ROLLBACK TO SP_FT_POST;
        RAISE;
    END POST_EVENT;

    --------------------------------------------------------------------------
    -- Public processing procedures.
    --------------------------------------------------------------------------
    PROCEDURE PROCESS_TRANSFER(P_CONTRACT_REF_NO IN VARCHAR2, P_USER_ID IN VARCHAR2) IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_ERR_CODE VARCHAR2(30);
        L_ERR_PARAMS VARCHAR2(4000);
    BEGIN
        LOAD_TRANSFER(P_CONTRACT_REF_NO, L_FT, L_ERR_CODE, L_ERR_PARAMS);
        IF NOT FN_PRE_PROCESS(L_FT, L_ERR_CODE, L_ERR_PARAMS) THEN
            RAISE_APPLICATION_ERROR(-20031, L_ERR_CODE || ': ' || L_ERR_PARAMS);
        END IF;
        POST_EVENT(P_CONTRACT_REF_NO, P_USER_ID, 'LIQD');
    END PROCESS_TRANSFER;

    PROCEDURE REVERSE_TRANSFER(P_CONTRACT_REF_NO IN VARCHAR2, P_USER_ID IN VARCHAR2) IS
    BEGIN
        POST_EVENT(P_CONTRACT_REF_NO, P_USER_ID, 'REVR');
    END REVERSE_TRANSFER;

    PROCEDURE CANCEL_TRANSFER(P_CONTRACT_REF_NO IN VARCHAR2, P_USER_ID IN VARCHAR2) IS
        L_STATUS VARCHAR2(10);
        L_AUTH VARCHAR2(1);
        L_EVENT_SEQ NUMBER;
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        SAVEPOINT SP_FT_CANCEL;
        SELECT PROCESS_STATUS, AUTH_STAT INTO L_STATUS, L_AUTH
          FROM FTTB_CONTRACT_MASTER
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO
         FOR UPDATE;
        IF L_AUTH <> 'U' OR L_STATUS <> 'CAPTURED' THEN
            RAISE_APPLICATION_ERROR(-20041, 'FT-024: Only unauthorized FT can be cancelled.');
        END IF;
        LOAD_TRANSFER(P_CONTRACT_REF_NO, L_FT, L_STATUS, L_AUTH);
        LOCK_ACCOUNTS(L_FT);
        CHANGE_HOLD(L_FT, -1);

        UPDATE FTTB_CONTRACT_MASTER
           SET PROCESS_STATUS = 'REJECTED', AUTH_STAT = 'R', RECORD_STAT = 'C'
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        UPDATE FTTB_CONTRACT_DETAILS SET CONTRACT_STATUS = 'CANCELLED' WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        UPDATE CSTB_CONTRACT SET CONTRACT_STATUS = 'C', RECORD_STAT = 'C' WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        LOG_EVENT(P_CONTRACT_REF_NO, 'CANC', 'PROCESSED', P_USER_ID, 'Unauthorized FT cancelled.', L_EVENT_SEQ);
    EXCEPTION WHEN OTHERS THEN
        ROLLBACK TO SP_FT_CANCEL;
        RAISE;
    END CANCEL_TRANSFER;

    --------------------------------------------------------------------------
    -- EOD simulation: copy eligible daily accounting entries to ACTB_HISTORY.
    --------------------------------------------------------------------------
    PROCEDURE EOD_ARCHIVE(P_AS_OF_DATE IN DATE) IS
    BEGIN
        INSERT INTO ACTB_HISTORY(
            MODULE, TRN_REF_NO, EVENT_SR_NO, EVENT, AC_ENTRY_SR_NO,
            AC_BRANCH, AC_NO, AC_CCY, DRCR_IND, TRN_CODE, AMOUNT_TAG,
            FCY_AMOUNT, EXCH_RATE, LCY_AMOUNT, RELATED_CUSTOMER,
            RELATED_ACCOUNT, RELATED_REFERENCE, MIS_FLAG, MIS_HEAD,
            TRN_DT, VALUE_DT, TXN_INIT_DATE, FINANCIAL_CYCLE, PERIOD_CODE,
            INSTRUMENT_CODE, BANK_CODE, TYPE, CATEGORY, CUST_GL, IB,
            FLG_POSITION_STATUS, GLMIS_UPDATE_FLAG, USER_ID, CURR_NO,
            BATCH_NO, PRINT_STAT, PRODUCT_ACCRUAL, AUTH_ID, PRODUCT,
            GLMIS_VAL_UPD_FLAG, EXTERNAL_REF_NO, DONT_SHOWIN_STMT,
            IC_BAL_INCLUSION, AML_EXCEPTION, ORIG_PNL_GL, STMT_DT, ENTRY_SEQ_NO
        )
        SELECT D.MODULE, D.TRN_REF_NO, D.EVENT_SR_NO, D.EVENT, D.AC_ENTRY_SR_NO,
               D.AC_BRANCH, D.AC_NO, D.AC_CCY, D.DRCR_IND, D.TRN_CODE, D.AMOUNT_TAG,
               D.FCY_AMOUNT, D.EXCH_RATE, D.LCY_AMOUNT, D.RELATED_CUSTOMER,
               D.RELATED_ACCOUNT, D.RELATED_REFERENCE, D.MIS_FLAG, D.MIS_HEAD,
               D.TRN_DT, D.VALUE_DT, D.TXN_INIT_DATE, D.FINANCIAL_CYCLE, D.PERIOD_CODE,
               D.INSTRUMENT_CODE, D.BANK_CODE, D.TYPE, D.CATEGORY, D.CUST_GL, D.IB,
               D.FLG_POSITION_STATUS, D.GLMIS_UPDATE_FLAG, D.USER_ID, D.CURR_NO,
               D.BATCH_NO, D.PRINT_STAT, D.PRODUCT_ACCRUAL, D.AUTH_ID, D.PRODUCT,
               D.GLMIS_VAL_UPD_FLAG, D.EXTERNAL_REF_NO, D.DONT_SHOWIN_STMT,
               D.IC_BAL_INCLUSION, D.AML_EXCEPTION, D.ORIG_PNL_GL, D.STMT_DT, D.ENTRY_SEQ_NO
          FROM ACTB_DAILY_LOG D
         WHERE D.MODULE = 'FT'
           AND D.TRN_DT < TRUNC(P_AS_OF_DATE) + 1
           AND NOT EXISTS(
                SELECT 1 FROM ACTB_HISTORY H
                 WHERE H.TRN_REF_NO = D.TRN_REF_NO
                   AND H.EVENT_SR_NO = D.EVENT_SR_NO
                   AND H.AC_ENTRY_SR_NO = D.AC_ENTRY_SR_NO
           );

        UPDATE ACTB_DAILY_LOG
           SET PROCESSED_FLAG = 'Y'
         WHERE MODULE = 'FT' AND TRN_DT < TRUNC(P_AS_OF_DATE) + 1;
    END EOD_ARCHIVE;

    --------------------------------------------------------------------------
    -- Query contract status.
    --------------------------------------------------------------------------
    PROCEDURE GET_STATUS(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_PROCESS_STATUS OUT VARCHAR2,
        P_AUTH_STAT OUT VARCHAR2,
        P_ERROR OUT VARCHAR2
    ) IS
    BEGIN
        SELECT PROCESS_STATUS, AUTH_STAT
          INTO P_PROCESS_STATUS, P_AUTH_STAT
          FROM FTTB_CONTRACT_MASTER
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        P_ERROR := NULL;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        P_PROCESS_STATUS := NULL; P_AUTH_STAT := NULL; P_ERROR := 'Contract not found.';
    END GET_STATUS;

END FTPKS_FTDTRONL_CUSTOM;
/
CREATE OR REPLACE PACKAGE BODY FTPKS_FTDTRONL_WS AS

    C_SOURCE_CODE CONSTANT VARCHAR2(15) := 'FT_INTERNAL';
    C_CATEGORY    CONSTANT VARCHAR2(4)  := 'IFT';

    PROCEDURE FAIL(P_CODE IN VARCHAR2, P_TEXT IN VARCHAR2) IS
    BEGIN
        RAISE_APPLICATION_ERROR(-20201, P_CODE || ': ' || P_TEXT);
    END FAIL;

    -- Splits "ORA-20001: FT-006: text" into code and text. Anything without an FT code
    -- is a technical error.
    PROCEDURE SET_ERROR(
        P_MESSAGE    IN  VARCHAR2,
        P_ERR_CODE   OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) IS
        L_LINE VARCHAR2(4000) := REGEXP_REPLACE(
            REGEXP_SUBSTR(P_MESSAGE, '[^' || CHR(10) || ']+'), '^(ORA-[0-9]{5}: *)+');
    BEGIN
        P_ERR_CODE := NVL(REGEXP_SUBSTR(L_LINE, '^FT-([A-Z]+-)?[0-9]{3}'), 'FT-999');
        P_ERR_PARAMS := REGEXP_REPLACE(L_LINE, '^FT-([A-Z]+-)?[0-9]{3}: *');
    END SET_ERROR;

    -- Same rule as CHECK_USER in PKG_ACCOUNT_SERVICING.
    PROCEDURE CHECK_USER(P_USER_ID IN VARCHAR2) IS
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
            FAIL('FT-026', 'User is not an active user.');
        END IF;
    END CHECK_USER;

    FUNCTION PRODUCT_FOR(P_CCY IN VARCHAR2) RETURN VARCHAR2 IS
        L_PRODUCT FTTM_PRODUCT.PRODUCT_CODE%TYPE;
    BEGIN
        SELECT MIN(PRODUCT_CODE)
          INTO L_PRODUCT
          FROM FTTM_PRODUCT
         WHERE PRODUCT_CATEGORY = C_CATEGORY
           AND DEFAULT_CURRENCY = P_CCY
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A';

        IF L_PRODUCT IS NULL THEN
            FAIL('FT-029', 'Internal transfer is not available in this currency.');
        END IF;
        RETURN L_PRODUCT;
    END PRODUCT_FOR;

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
        L_FT         FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_ERR_CODE   VARCHAR2(4000);
        L_ERR_PARAMS VARCHAR2(4000);
    BEGIN
        SAVEPOINT SP_WS_NEW;

        IF TRIM(P_SOURCE_REF) IS NULL OR LENGTH(TRIM(P_SOURCE_REF)) > 16 THEN
            FAIL('FT-001', 'Source reference is required, with at most 16 characters.');
        END IF;
        CHECK_USER(TRIM(P_MAKER_ID));

        -- Accounting between branches needs interbranch GL entries, which are not set up.
        IF TRIM(P_DR_ACC_BRN) <> TRIM(P_CR_ACC_BRN) THEN
            FAIL('FT-021', 'Both accounts must be in the same branch.');
        END IF;
        -- Posting happens on authorization, so other value dates would be posted wrongly.
        IF TRUNC(P_VALUE_DATE) <> TRUNC(SYSDATE) THEN
            FAIL('FT-023', 'Value date must be today.');
        END IF;

        L_FT.SOURCE_CODE     := C_SOURCE_CODE;
        L_FT.SOURCE_REF      := TRIM(P_SOURCE_REF);
        L_FT.CONTRACT_REF_NO := 'FT' || TO_CHAR(SYSDATE, 'YYMMDD') ||
                                LPAD(FTSQ_CONTRACT_REF.NEXTVAL, 8, '0');
        -- Unique over all contracts in CSTB_CONTRACT, so it must not depend on the source.
        L_FT.USER_REF_NO     := L_FT.CONTRACT_REF_NO;
        L_FT.DR_ACC_BRN      := TRIM(P_DR_ACC_BRN);
        L_FT.DR_ACCOUNT      := TRIM(P_DR_ACCOUNT);
        L_FT.CR_ACC_BRN      := TRIM(P_CR_ACC_BRN);
        L_FT.CR_ACCOUNT      := TRIM(P_CR_ACCOUNT);
        L_FT.DR_CCY          := UPPER(TRIM(P_CCY));
        L_FT.PRODUCT_CODE    := PRODUCT_FOR(L_FT.DR_CCY);
        L_FT.DR_AMOUNT       := P_AMOUNT;
        L_FT.VALUE_DATE      := TRUNC(P_VALUE_DATE);
        L_FT.NARRATIVE       := TRIM(P_NARRATIVE);
        L_FT.MAKER_ID        := TRIM(P_MAKER_ID);

        FTPKS_FTDTRONL_CUSTOM.CREATE_TRANSFER(L_FT, L_ERR_CODE, L_ERR_PARAMS);
        IF L_ERR_CODE IS NOT NULL THEN
            -- Two simultaneous requests with one source reference: the second hits the unique key.
            IF INSTR(L_ERR_PARAMS, 'UK_FTTB_CM_SRC') > 0 THEN
                FAIL('FT-017', 'Source reference already exists.');
            END IF;
            SET_ERROR(L_ERR_PARAMS, P_ERR_CODE, P_ERR_PARAMS);
            P_ERR_CODE := L_ERR_CODE;
            ROLLBACK TO SP_WS_NEW;
            RETURN;
        END IF;

        INSERT INTO FTTB_CONTRACT_MCK(CONTRACT_REF_NO, APPROVAL_NO, DECISION, MAKER_ID)
        VALUES(L_FT.CONTRACT_REF_NO, 1, 'PENDING', L_FT.MAKER_ID);

        P_CONTRACT_REF_NO := L_FT.CONTRACT_REF_NO;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_WS_NEW;
            SET_ERROR(SQLERRM, P_ERR_CODE, P_ERR_PARAMS);
    END PR_NEW;

    -- Locks a waiting transfer of this API and refuses its maker as checker.
    PROCEDURE LOCK_PENDING(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_VALUE_DATE      OUT DATE
    ) IS
        L_AUTH_STAT FTTB_CONTRACT_MASTER.AUTH_STAT%TYPE;
        L_MAKER_ID  FTTB_CONTRACT_MASTER.MAKER_ID%TYPE;
    BEGIN
        CHECK_USER(P_CHECKER_ID);

        SELECT AUTH_STAT, MAKER_ID, VALUE_DATE
          INTO L_AUTH_STAT, L_MAKER_ID, P_VALUE_DATE
          FROM FTTB_CONTRACT_MASTER
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO
           AND SOURCE_CODE = C_SOURCE_CODE
           FOR UPDATE;

        IF L_AUTH_STAT <> 'U' THEN
            FAIL('FT-024', 'Transfer is not waiting for authorization.');
        END IF;
        IF L_MAKER_ID = P_CHECKER_ID THEN
            FAIL('FT-025', 'Checker must be different from maker.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            FAIL('FT-019', 'Transfer does not exist.');
    END LOCK_PENDING;

    PROCEDURE SAVE_DECISION(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_CHECKER_ID      IN VARCHAR2,
        P_DECISION        IN VARCHAR2,
        P_COMMENTS        IN VARCHAR2
    ) IS
    BEGIN
        UPDATE FTTB_CONTRACT_MCK
           SET DECISION = P_DECISION, CHECKER_ID = P_CHECKER_ID,
               DECISION_DATE = SYSTIMESTAMP, COMMENTS = P_COMMENTS
         WHERE CONTRACT_REF_NO = P_CONTRACT_REF_NO
           AND APPROVAL_NO = 1;
    END SAVE_DECISION;

    PROCEDURE PR_AUTHORIZE(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_REF        VARCHAR2(4000) := TRIM(P_CONTRACT_REF_NO);
        L_CHECKER    VARCHAR2(4000) := TRIM(P_CHECKER_ID);
        L_VALUE_DATE DATE;
    BEGIN
        SAVEPOINT SP_WS_AUTHORIZE;

        LOCK_PENDING(L_REF, L_CHECKER, L_VALUE_DATE);
        IF L_VALUE_DATE < TRUNC(SYSDATE) THEN
            FAIL('FT-028', 'Value date has passed. Reject the transfer and enter it again.');
        END IF;

        FTPKS_FTDTRONL_CUSTOM.AUTHORIZE_TRANSFER(L_REF, L_CHECKER);
        FTPKS_FTDTRONL_CUSTOM.PROCESS_TRANSFER(L_REF, L_CHECKER);
        SAVE_DECISION(L_REF, L_CHECKER, 'APPROVED', NULL);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_WS_AUTHORIZE;
            SET_ERROR(SQLERRM, P_ERR_CODE, P_ERR_PARAMS);
    END PR_AUTHORIZE;

    PROCEDURE PR_REJECT(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_REF        VARCHAR2(4000) := TRIM(P_CONTRACT_REF_NO);
        L_CHECKER    VARCHAR2(4000) := TRIM(P_CHECKER_ID);
        L_VALUE_DATE DATE;
    BEGIN
        SAVEPOINT SP_WS_REJECT;

        IF TRIM(P_REMARKS) IS NULL OR LENGTH(TRIM(P_REMARKS)) > 500 THEN
            FAIL('FT-027', 'Remarks are required, with at most 500 characters.');
        END IF;
        LOCK_PENDING(L_REF, L_CHECKER, L_VALUE_DATE);

        FTPKS_FTDTRONL_CUSTOM.CANCEL_TRANSFER(L_REF, L_CHECKER);
        UPDATE FTTB_CONTRACT_MASTER
           SET CHECKER_ID = L_CHECKER, CHECKER_DT_STAMP = SYSDATE
         WHERE CONTRACT_REF_NO = L_REF;
        SAVE_DECISION(L_REF, L_CHECKER, 'REJECTED', TRIM(P_REMARKS));
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_WS_REJECT;
            SET_ERROR(SQLERRM, P_ERR_CODE, P_ERR_PARAMS);
    END PR_REJECT;

END FTPKS_FTDTRONL_WS;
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
                 -- The table allows the words; FTPKS_FTDTRONL_CUSTOM uses the letters.
                 WHERE PROCESS_STATUS IN ('CAPTURED', 'AUTHORIZED', 'U', 'A')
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
            FTPKS_FTDTRONL_CUSTOM.CREATE_TRANSFER(L_FT, L_ERR_CODE, L_ERR_PARAMS);
            IF L_ERR_CODE IS NOT NULL THEN
                RAISE_APPLICATION_ERROR(-20113, L_ERR_PARAMS);
            END IF;
            FTPKS_FTDTRONL_CUSTOM.AUTHORIZE_TRANSFER(L_FT.CONTRACT_REF_NO, P_CHECKER);
            FTPKS_FTDTRONL_CUSTOM.PROCESS_TRANSFER(L_FT.CONTRACT_REF_NO, P_CHECKER);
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
