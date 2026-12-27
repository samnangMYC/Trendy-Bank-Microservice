-- FTPKS_FTDTRONL_WS: scalar API over FTPKS_FTDTRONL_CUSTOM, called by fund-transfer-service.
SET DEFINE OFF
SET SQLBLANKLINES ON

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
SHOW ERRORS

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
SHOW ERRORS
