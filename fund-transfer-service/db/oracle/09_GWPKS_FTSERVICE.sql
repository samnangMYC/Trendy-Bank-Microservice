-- Entry point of fund-transfer-service for internal transfers.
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
