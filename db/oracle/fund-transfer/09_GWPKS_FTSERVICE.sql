-- Entry point of fund-transfer-service for internal transfers.
-- Needs common/SMPKS_USER.sql and common/GWPKS_MSG_LOG.sql.
CREATE OR REPLACE PACKAGE GWPKS_FTSERVICE AUTHID DEFINER AS

    -- Every procedure leaves P_ERR_CODE null on success. Otherwise it holds an FT-... code,
    -- P_ERR_PARAMS holds the text, and nothing was changed. The caller commits. Only the log of received
    -- requests (GWTB_MSG_IN_LOG, for PR_NEW and PR_NEW_CHANNEL) is saved in any case.
    --
    -- FT-039 is a question and not a refusal: the text lists warnings. Send the same call again with
    -- P_ACCEPT_OVERRIDES = 'Y' after the user has read and confirmed them.

    ------------------------------------------------------------
    -- TRF-001: staff in a branch enter an unauthorized internal transfer. The same request with the same source
    -- reference is a retry: it changes nothing and returns the first transfer, whatever its status is
    -- now. Another request with a used reference is refused with FT-017.
    -- P_HOLD = 'Y' saves the transfer on hold: it may be incomplete, holds no money and waits for nobody.
    -- PR_AMEND completes it, PR_DELETE drops it.
    ------------------------------------------------------------
    PROCEDURE PR_NEW(
        P_SOURCE_REF      IN  VARCHAR2,   -- Idempotency key, at most 16 characters
        P_DR_ACC_BRN      IN  VARCHAR2,
        P_DR_ACCOUNT      IN  VARCHAR2,
        P_CR_ACC_BRN      IN  VARCHAR2,
        P_CR_ACCOUNT      IN  VARCHAR2,
        P_CCY             IN  VARCHAR2,
        P_AMOUNT          IN  NUMBER,
        P_VALUE_DATE      IN  DATE,       -- Null for today; other days if FTTM_PRODUCT_PREF allows them
        P_NARRATIVE       IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_CONTRACT_REF_NO OUT VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2,
        P_ACCEPT_OVERRIDES IN VARCHAR2 DEFAULT 'N',
        P_HOLD            IN  VARCHAR2 DEFAULT 'N'
    );

    ------------------------------------------------------------
    -- TRF-006: the maker corrects a transfer that is on hold, waits for its checker or was rejected. All
    -- fields are replaced, also by null. The old values stay in FTTB_CONTRACT_VERSION, and the transfer
    -- waits for a checker again.
    ------------------------------------------------------------
    PROCEDURE PR_AMEND(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_DR_ACC_BRN      IN  VARCHAR2,
        P_DR_ACCOUNT      IN  VARCHAR2,
        P_CR_ACC_BRN      IN  VARCHAR2,
        P_CR_ACCOUNT      IN  VARCHAR2,
        P_CCY             IN  VARCHAR2,
        P_AMOUNT          IN  NUMBER,
        P_VALUE_DATE      IN  DATE,
        P_NARRATIVE       IN  VARCHAR2,
        P_USER_ID         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2,
        P_ACCEPT_OVERRIDES IN VARCHAR2 DEFAULT 'N'
    );

    ------------------------------------------------------------
    -- TRF-007: the maker withdraws a transfer that is not authorized
    ------------------------------------------------------------
    PROCEDURE PR_DELETE(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_USER_ID         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- TRF-005: a customer enters an internal transfer in a channel, a source of type C in FTTM_SOURCE.
    -- The channel has already checked who the customer is; the debit account must belong to them. The
    -- maker is the channel. Up to AUTO_AUTH_LIMIT of the channel the transfer is posted at once, with
    -- SYSTEM as the checker; above it, or with a warning, it waits for a checker. Retries work as in PR_NEW.
    ------------------------------------------------------------
    PROCEDURE PR_NEW_CHANNEL(
        P_SOURCE_CODE     IN  VARCHAR2,   -- MOBILE, INTERNET, ...
        P_CUSTOMER_NO     IN  VARCHAR2,
        P_SOURCE_REF      IN  VARCHAR2,   -- Idempotency key within the channel
        P_DR_ACC_BRN      IN  VARCHAR2,
        P_DR_ACCOUNT      IN  VARCHAR2,
        P_CR_ACC_BRN      IN  VARCHAR2,
        P_CR_ACCOUNT      IN  VARCHAR2,
        P_CCY             IN  VARCHAR2,
        P_AMOUNT          IN  NUMBER,
        P_NARRATIVE       IN  VARCHAR2,
        P_CONTRACT_REF_NO OUT VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- TRF-003: one approval. The last one posts the transfer in the same unit. Afterwards the status is
    --   CAPTURED           another person has to approve it too (FTTM_APPROVAL_LEVEL)
    --   PROCESSED          posted
    --   PENDING_RELEASE    waits for its value date
    --   FUNDING_EXCEPTION  the money is not there any more; authorize again to retry, or reject
    -- The P_REKEY_ parameters are needed if REKEY_FIELDS of FTTM_PRODUCT_PREF names them: the checker
    -- types these values again.
    ------------------------------------------------------------
    PROCEDURE PR_AUTHORIZE(
        P_CONTRACT_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID       IN  VARCHAR2,
        P_ERR_CODE         OUT VARCHAR2,
        P_ERR_PARAMS       OUT VARCHAR2,
        P_ACCEPT_OVERRIDES IN  VARCHAR2 DEFAULT 'N',
        P_REKEY_AMOUNT     IN  NUMBER   DEFAULT NULL,
        P_REKEY_VALUE_DATE IN  DATE     DEFAULT NULL,
        P_REKEY_DR_ACCOUNT IN  VARCHAR2 DEFAULT NULL,
        P_REKEY_CR_ACCOUNT IN  VARCHAR2 DEFAULT NULL
    );

    ------------------------------------------------------------
    -- TRF-004: the checker refuses a transfer and says why. The maker can then correct or delete it. A
    -- transfer that was already approved, but is not posted, is cancelled.
    ------------------------------------------------------------
    PROCEDURE PR_REJECT(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- TRF-008, 009, 010: one user asks to reverse a posted transfer, another one approves or rejects that.
    -- The approval posts the opposite entries on today's date.
    ------------------------------------------------------------
    PROCEDURE PR_REQUEST_REVERSAL(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_USER_ID         IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_KEEP_CHARGES    IN  VARCHAR2,   -- Y: the customer does not get the charges back
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

    PROCEDURE PR_APPROVE_REVERSAL(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

    PROCEDURE PR_REJECT_REVERSAL(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    );

END GWPKS_FTSERVICE;
/
CREATE OR REPLACE PACKAGE BODY GWPKS_FTSERVICE AS

    FUNCTION FN_CHECK_USER(
        P_USER_ID    IN VARCHAR2,
        P_ERR_CODE   IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        IF NOT SMPKS_USER.FN_IS_ACTIVE(P_USER_ID) THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-026', 'User is not an active user.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        RETURN TRUE;
    END FN_CHECK_USER;

    FUNCTION FN_CHECK_REMARKS(
        P_REMARKS    IN VARCHAR2,
        P_ERR_CODE   IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        IF TRIM(P_REMARKS) IS NULL OR LENGTH(TRIM(P_REMARKS)) > 500 THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-027', 'Remarks are required, with at most 500 characters.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        RETURN TRUE;
    END FN_CHECK_REMARKS;

    -- The payout of an account closure has no row in FTTM_SOURCE and is not handled here.
    FUNCTION FN_CHECK_EXISTS(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_ERR_CODE        IN OUT VARCHAR2,
        P_ERR_PARAMS      IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM FTTB_CONTRACT_MASTER M
          JOIN FTTM_SOURCE S ON S.SOURCE_CODE = M.SOURCE_CODE
         WHERE M.CONTRACT_REF_NO = P_CONTRACT_REF_NO;
        IF L_COUNT = 0 THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-019', 'Transfer does not exist.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        RETURN TRUE;
    END FN_CHECK_EXISTS;

    -- Writes the request to the log of received messages.
    FUNCTION FN_LOG_REQUEST(P_FT IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL, P_CUSTOMER_NO IN VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
        L_JSON JSON_OBJECT_T := JSON_OBJECT_T();
    BEGIN
        L_JSON.PUT('drAccBrn', P_FT.DR_ACC_BRN);
        L_JSON.PUT('drAccount', P_FT.DR_ACCOUNT);
        L_JSON.PUT('crAccBrn', P_FT.CR_ACC_BRN);
        L_JSON.PUT('crAccount', P_FT.CR_ACCOUNT);
        L_JSON.PUT('ccy', P_FT.DR_CCY);
        L_JSON.PUT('amount', P_FT.DR_AMOUNT);
        L_JSON.PUT('valueDate', TO_CHAR(P_FT.VALUE_DATE, 'YYYY-MM-DD'));
        L_JSON.PUT('narrative', P_FT.NARRATIVE);
        L_JSON.PUT('makerId', P_FT.MAKER_ID);
        L_JSON.PUT('customerNo', P_CUSTOMER_NO);
        RETURN GWPKS_MSG_LOG.FN_RECEIVED(
            P_FT.SOURCE_CODE, P_FT.SOURCE_REF, P_FT.DR_ACC_BRN, 'FT', FTPKS_FTDTRONL_MAIN.C_FUNCTION_ID, L_JSON.TO_STRING);
    END FN_LOG_REQUEST;

    PROCEDURE PR_LOG_RESULT(
        P_MSG_REF_NO      IN VARCHAR2,
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_ERR_CODE        IN VARCHAR2,
        P_ERR_PARAMS      IN VARCHAR2
    ) IS
    BEGIN
        IF P_ERR_CODE IS NULL THEN
            GWPKS_MSG_LOG.PR_SUCCEEDED(P_MSG_REF_NO, P_CONTRACT_REF_NO);
        ELSE
            GWPKS_MSG_LOG.PR_FAILED(P_MSG_REF_NO, P_ERR_CODE, P_ERR_PARAMS);
        END IF;
    END PR_LOG_RESULT;

    -- Stores a new transfer, or finds the first one if this is a retry. The caller has filled in the
    -- source and the maker and checked both.
    PROCEDURE PR_ENTER(
        P_ACTION_CODE     IN  VARCHAR2,   -- NEW or HOLD
        P_FT              IN  FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_CONTRACT_REF_NO OUT VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_FT    FTPKS_FTDTRONL_MAIN.TY_FTDTRONL := P_FT;
        L_FOUND VARCHAR2(10);
    BEGIN
        SAVEPOINT SP_FTSERVICE_ENTER;

        IF L_FT.SOURCE_REF IS NULL OR LENGTH(L_FT.SOURCE_REF) > 16 THEN
            P_ERR_CODE   := 'FT-001';
            P_ERR_PARAMS := 'Source reference is required, with at most 16 characters.';
            RETURN;
        END IF;

        -- Before the limits and the balance: the first transfer already used both.
        L_FOUND := FTPKS_FTDTRONL_KERNEL.FN_FIND_SOURCE_REF(P_FT, P_CONTRACT_REF_NO);
        IF L_FOUND = 'DIFFERENT' THEN
            P_ERR_CODE   := 'FT-017';
            P_ERR_PARAMS := 'Source reference was already used for another transfer.';
        END IF;
        IF L_FOUND IS NOT NULL THEN
            RETURN;
        END IF;

        L_FT.CONTRACT_REF_NO := FTPKS_FTDTRONL_UTILS.FN_NEW_CONTRACT_REF(L_FT.DR_ACC_BRN);
        -- Unique over all contracts in CSTB_CONTRACT, so it must not depend on the source.
        L_FT.USER_REF_NO     := L_FT.CONTRACT_REF_NO;
        IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                   P_ACTION_CODE, L_FT, P_ERR_CODE, P_ERR_PARAMS) THEN
            -- The first request may have been committed while this one waited for the accounts.
            IF FTPKS_FTDTRONL_KERNEL.FN_FIND_SOURCE_REF(P_FT, P_CONTRACT_REF_NO) = 'SAME' THEN
                P_ERR_CODE   := NULL;
                P_ERR_PARAMS := NULL;
            END IF;
            RETURN;
        END IF;

        IF P_ACTION_CODE = FTPKS_FTDTRONL_MAIN.C_NEW AND FTPKS_FTDTRONL_SOURCE.FN_AUTO_AUTHORIZES(L_FT) THEN
            L_FT.CHECKER_ID := FTPKS_FTDTRONL_UTILS.C_SYSTEM_USER;
            L_FT.REMARKS    := 'Within the automatic limit of the channel.';
            IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                       FTPKS_FTDTRONL_MAIN.C_AUTH, L_FT, P_ERR_CODE, P_ERR_PARAMS) THEN
                ROLLBACK TO SP_FTSERVICE_ENTER;
                RETURN;
            END IF;
        END IF;
        P_CONTRACT_REF_NO := L_FT.CONTRACT_REF_NO;
    EXCEPTION
        WHEN OTHERS THEN
            P_CONTRACT_REF_NO := NULL;
            P_ERR_CODE        := 'FT-999';
            P_ERR_PARAMS      := SQLERRM;
            ROLLBACK TO SP_FTSERVICE_ENTER;
    END PR_ENTER;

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
        P_ERR_PARAMS      OUT VARCHAR2,
        P_ACCEPT_OVERRIDES IN VARCHAR2 DEFAULT 'N',
        P_HOLD            IN  VARCHAR2 DEFAULT 'N'
    ) IS
        L_FT      FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_MESSAGE VARCHAR2(50);
    BEGIN
        L_FT.SOURCE_CODE := FTPKS_FTDTRONL_UTILS.C_SOURCE_INTERNAL;
        L_FT.SOURCE_REF  := TRIM(P_SOURCE_REF);
        L_FT.DR_ACC_BRN  := TRIM(P_DR_ACC_BRN);
        L_FT.DR_ACCOUNT  := TRIM(P_DR_ACCOUNT);
        L_FT.CR_ACC_BRN  := TRIM(P_CR_ACC_BRN);
        L_FT.CR_ACCOUNT  := TRIM(P_CR_ACCOUNT);
        L_FT.DR_CCY      := UPPER(TRIM(P_CCY));
        L_FT.DR_AMOUNT   := P_AMOUNT;
        L_FT.VALUE_DATE  := P_VALUE_DATE;
        L_FT.NARRATIVE   := TRIM(P_NARRATIVE);
        L_FT.MAKER_ID    := TRIM(P_MAKER_ID);
        L_FT.ACCEPT_OVERRIDES := P_ACCEPT_OVERRIDES;
        L_MESSAGE := FN_LOG_REQUEST(L_FT);
        IF FN_CHECK_USER(L_FT.MAKER_ID, P_ERR_CODE, P_ERR_PARAMS) THEN
            PR_ENTER(CASE P_HOLD WHEN 'Y' THEN FTPKS_FTDTRONL_MAIN.C_HOLD ELSE FTPKS_FTDTRONL_MAIN.C_NEW END,
                     L_FT, P_CONTRACT_REF_NO, P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        PR_LOG_RESULT(L_MESSAGE, P_CONTRACT_REF_NO, P_ERR_CODE, P_ERR_PARAMS);
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
    END PR_NEW;

    -- An action on a stored transfer by a person. P_FT holds the reference, the user as CHECKER_ID and
    -- what the action needs.
    PROCEDURE PR_ACT(
        P_ACTION_CODE     IN  VARCHAR2,
        P_FT              IN OUT NOCOPY FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
    BEGIN
        IF FN_CHECK_USER(P_FT.CHECKER_ID, P_ERR_CODE, P_ERR_PARAMS)
           AND FN_CHECK_EXISTS(P_FT.CONTRACT_REF_NO, P_ERR_CODE, P_ERR_PARAMS)
           AND FTPKS_FTDTRONL_MAIN.FN_MAIN(P_ACTION_CODE, P_FT, P_ERR_CODE, P_ERR_PARAMS) THEN
            P_ERR_CODE   := NULL;
            P_ERR_PARAMS := NULL;
        END IF;
    END PR_ACT;

    PROCEDURE PR_AMEND(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_DR_ACC_BRN      IN  VARCHAR2,
        P_DR_ACCOUNT      IN  VARCHAR2,
        P_CR_ACC_BRN      IN  VARCHAR2,
        P_CR_ACCOUNT      IN  VARCHAR2,
        P_CCY             IN  VARCHAR2,
        P_AMOUNT          IN  NUMBER,
        P_VALUE_DATE      IN  DATE,
        P_NARRATIVE       IN  VARCHAR2,
        P_USER_ID         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2,
        P_ACCEPT_OVERRIDES IN VARCHAR2 DEFAULT 'N'
    ) IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        L_FT.CONTRACT_REF_NO := TRIM(P_CONTRACT_REF_NO);
        L_FT.CHECKER_ID      := TRIM(P_USER_ID);
        L_FT.DR_ACC_BRN      := TRIM(P_DR_ACC_BRN);
        L_FT.DR_ACCOUNT      := TRIM(P_DR_ACCOUNT);
        L_FT.CR_ACC_BRN      := TRIM(P_CR_ACC_BRN);
        L_FT.CR_ACCOUNT      := TRIM(P_CR_ACCOUNT);
        L_FT.DR_CCY          := UPPER(TRIM(P_CCY));
        L_FT.DR_AMOUNT       := P_AMOUNT;
        L_FT.VALUE_DATE      := P_VALUE_DATE;
        L_FT.NARRATIVE       := TRIM(P_NARRATIVE);
        L_FT.ACCEPT_OVERRIDES := P_ACCEPT_OVERRIDES;
        PR_ACT(FTPKS_FTDTRONL_MAIN.C_AMEND, L_FT, P_ERR_CODE, P_ERR_PARAMS);
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
    END PR_AMEND;

    PROCEDURE PR_DELETE(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_USER_ID         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        L_FT.CONTRACT_REF_NO := TRIM(P_CONTRACT_REF_NO);
        L_FT.CHECKER_ID      := TRIM(P_USER_ID);
        PR_ACT(FTPKS_FTDTRONL_MAIN.C_DELETE, L_FT, P_ERR_CODE, P_ERR_PARAMS);
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
    END PR_DELETE;

    PROCEDURE PR_NEW_CHANNEL(
        P_SOURCE_CODE     IN  VARCHAR2,
        P_CUSTOMER_NO     IN  VARCHAR2,
        P_SOURCE_REF      IN  VARCHAR2,
        P_DR_ACC_BRN      IN  VARCHAR2,
        P_DR_ACCOUNT      IN  VARCHAR2,
        P_CR_ACC_BRN      IN  VARCHAR2,
        P_CR_ACCOUNT      IN  VARCHAR2,
        P_CCY             IN  VARCHAR2,
        P_AMOUNT          IN  NUMBER,
        P_NARRATIVE       IN  VARCHAR2,
        P_CONTRACT_REF_NO OUT VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_FT      FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_OWNED   NUMBER;
        L_MESSAGE VARCHAR2(50);

        FUNCTION FN_CHECK_CHANNEL RETURN BOOLEAN IS
        BEGIN
            IF NOT FTPKS_FTDTRONL_SOURCE.FN_IS_OPEN(L_FT.SOURCE_CODE, FTPKS_FTDTRONL_SOURCE.C_CHANNEL) THEN
                RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                    'FT-034', 'The channel is not available.', P_ERR_CODE, P_ERR_PARAMS);
            END IF;
            -- The same answer for a missing account and for one of another customer.
            SELECT COUNT(*)
              INTO L_OWNED
              FROM STTM_CUST_ACCOUNT
             WHERE BRANCH_CODE = L_FT.DR_ACC_BRN
               AND CUST_AC_NO = L_FT.DR_ACCOUNT
               AND CUST_NO = TRIM(P_CUSTOMER_NO);
            IF L_OWNED = 0 THEN
                RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                    'FT-ACC-006', 'The customer has no such debit account.', P_ERR_CODE, P_ERR_PARAMS);
            END IF;
            RETURN TRUE;
        END FN_CHECK_CHANNEL;
    BEGIN
        L_FT.SOURCE_CODE := TRIM(P_SOURCE_CODE);
        L_FT.SOURCE_REF  := TRIM(P_SOURCE_REF);
        L_FT.DR_ACC_BRN  := TRIM(P_DR_ACC_BRN);
        L_FT.DR_ACCOUNT  := TRIM(P_DR_ACCOUNT);
        L_FT.CR_ACC_BRN  := TRIM(P_CR_ACC_BRN);
        L_FT.CR_ACCOUNT  := TRIM(P_CR_ACCOUNT);
        L_FT.DR_CCY      := UPPER(TRIM(P_CCY));
        L_FT.DR_AMOUNT   := P_AMOUNT;
        L_FT.NARRATIVE   := TRIM(P_NARRATIVE);
        L_FT.MAKER_ID    := L_FT.SOURCE_CODE;
        L_MESSAGE := FN_LOG_REQUEST(L_FT, TRIM(P_CUSTOMER_NO));
        IF FN_CHECK_CHANNEL THEN
            PR_ENTER(FTPKS_FTDTRONL_MAIN.C_NEW, L_FT, P_CONTRACT_REF_NO, P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        PR_LOG_RESULT(L_MESSAGE, P_CONTRACT_REF_NO, P_ERR_CODE, P_ERR_PARAMS);
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
    END PR_NEW_CHANNEL;

    PROCEDURE PR_AUTHORIZE(
        P_CONTRACT_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID       IN  VARCHAR2,
        P_ERR_CODE         OUT VARCHAR2,
        P_ERR_PARAMS       OUT VARCHAR2,
        P_ACCEPT_OVERRIDES IN  VARCHAR2 DEFAULT 'N',
        P_REKEY_AMOUNT     IN  NUMBER   DEFAULT NULL,
        P_REKEY_VALUE_DATE IN  DATE     DEFAULT NULL,
        P_REKEY_DR_ACCOUNT IN  VARCHAR2 DEFAULT NULL,
        P_REKEY_CR_ACCOUNT IN  VARCHAR2 DEFAULT NULL
    ) IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        L_FT.CONTRACT_REF_NO  := TRIM(P_CONTRACT_REF_NO);
        L_FT.CHECKER_ID       := TRIM(P_CHECKER_ID);
        L_FT.ACCEPT_OVERRIDES := P_ACCEPT_OVERRIDES;
        L_FT.REKEY_AMOUNT     := P_REKEY_AMOUNT;
        L_FT.REKEY_VALUE_DATE := P_REKEY_VALUE_DATE;
        L_FT.REKEY_DR_ACCOUNT := TRIM(P_REKEY_DR_ACCOUNT);
        L_FT.REKEY_CR_ACCOUNT := TRIM(P_REKEY_CR_ACCOUNT);
        PR_ACT(FTPKS_FTDTRONL_MAIN.C_AUTH, L_FT, P_ERR_CODE, P_ERR_PARAMS);
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
    END PR_AUTHORIZE;

    PROCEDURE PR_REJECT(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        IF NOT FN_CHECK_REMARKS(P_REMARKS, P_ERR_CODE, P_ERR_PARAMS) THEN
            RETURN;
        END IF;
        L_FT.CONTRACT_REF_NO := TRIM(P_CONTRACT_REF_NO);
        L_FT.CHECKER_ID      := TRIM(P_CHECKER_ID);
        L_FT.REMARKS         := TRIM(P_REMARKS);
        PR_ACT(FTPKS_FTDTRONL_MAIN.C_REJECT, L_FT, P_ERR_CODE, P_ERR_PARAMS);
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
    END PR_REJECT;

    PROCEDURE PR_REQUEST_REVERSAL(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_USER_ID         IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_KEEP_CHARGES    IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_DONE BOOLEAN;
    BEGIN
        L_DONE := FN_CHECK_REMARKS(P_REASON, P_ERR_CODE, P_ERR_PARAMS)
            AND FN_CHECK_USER(TRIM(P_USER_ID), P_ERR_CODE, P_ERR_PARAMS)
            AND FN_CHECK_EXISTS(TRIM(P_CONTRACT_REF_NO), P_ERR_CODE, P_ERR_PARAMS)
            AND FTPKS_FTDTRONL_REVERSAL.FN_REQUEST(
                    TRIM(P_CONTRACT_REF_NO), TRIM(P_REASON), CASE P_KEEP_CHARGES WHEN 'Y' THEN 'Y' ELSE 'N' END,
                    TRIM(P_USER_ID), P_ERR_CODE, P_ERR_PARAMS);
    EXCEPTION
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
    END PR_REQUEST_REVERSAL;

    PROCEDURE PR_DECIDE_REVERSAL(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_APPROVE         IN  BOOLEAN,
        P_REMARKS         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
        L_DONE BOOLEAN;
        E_BUSY EXCEPTION;
        PRAGMA EXCEPTION_INIT(E_BUSY, -30006);
    BEGIN
        SAVEPOINT SP_FTSERVICE_REVERSAL;
        L_DONE := FN_CHECK_USER(TRIM(P_CHECKER_ID), P_ERR_CODE, P_ERR_PARAMS)
            AND FN_CHECK_EXISTS(TRIM(P_CONTRACT_REF_NO), P_ERR_CODE, P_ERR_PARAMS)
            AND FTPKS_FTDTRONL_REVERSAL.FN_DECIDE(
                    TRIM(P_CONTRACT_REF_NO), P_APPROVE, P_REMARKS, TRIM(P_CHECKER_ID), P_ERR_CODE, P_ERR_PARAMS);
    EXCEPTION
        WHEN E_BUSY THEN
            P_ERR_CODE   := 'FT-033';
            P_ERR_PARAMS := 'The transfer is used by another transaction. Try again.';
            ROLLBACK TO SP_FTSERVICE_REVERSAL;
        WHEN OTHERS THEN
            P_ERR_CODE   := 'FT-999';
            P_ERR_PARAMS := SQLERRM;
            ROLLBACK TO SP_FTSERVICE_REVERSAL;
    END PR_DECIDE_REVERSAL;

    PROCEDURE PR_APPROVE_REVERSAL(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
    BEGIN
        PR_DECIDE_REVERSAL(P_CONTRACT_REF_NO, P_CHECKER_ID, TRUE, NULL, P_ERR_CODE, P_ERR_PARAMS);
    END PR_APPROVE_REVERSAL;

    PROCEDURE PR_REJECT_REVERSAL(
        P_CONTRACT_REF_NO IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2,
        P_ERR_CODE        OUT VARCHAR2,
        P_ERR_PARAMS      OUT VARCHAR2
    ) IS
    BEGIN
        IF FN_CHECK_REMARKS(P_REMARKS, P_ERR_CODE, P_ERR_PARAMS) THEN
            PR_DECIDE_REVERSAL(P_CONTRACT_REF_NO, P_CHECKER_ID, FALSE, TRIM(P_REMARKS), P_ERR_CODE, P_ERR_PARAMS);
        END IF;
    END PR_REJECT_REVERSAL;

END GWPKS_FTSERVICE;
/
