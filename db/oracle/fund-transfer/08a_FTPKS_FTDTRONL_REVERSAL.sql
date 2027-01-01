-- Reversal of a posted transfer with a maker and a checker, in LABFT_REVERSAL. One user asks for it and
-- gives the reason, another one approves it, and then it is posted. The package name is ours.
CREATE OR REPLACE PACKAGE FTPKS_FTDTRONL_REVERSAL AS

    -- Each returns FALSE with an error code and text, and then nothing was changed. The caller has checked
    -- that the user is active, and commits.
    FUNCTION FN_REQUEST(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_REASON          IN VARCHAR2,
        P_KEEP_CHARGES    IN VARCHAR2,   -- Y returns the amount but not the charges
        P_USER_ID         IN VARCHAR2,
        P_ERR_CODE        IN OUT VARCHAR2,
        P_ERR_PARAMS      IN OUT VARCHAR2
    ) RETURN BOOLEAN;

    -- P_APPROVE FALSE rejects the request; P_REMARKS says why. The transfer can be requested again.
    FUNCTION FN_DECIDE(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_APPROVE         IN BOOLEAN,
        P_REMARKS         IN VARCHAR2,
        P_USER_ID         IN VARCHAR2,
        P_ERR_CODE        IN OUT VARCHAR2,
        P_ERR_PARAMS      IN OUT VARCHAR2
    ) RETURN BOOLEAN;

END FTPKS_FTDTRONL_REVERSAL;
/
CREATE OR REPLACE PACKAGE BODY FTPKS_FTDTRONL_REVERSAL AS

    -- Loads the transfer and checks the rights of the user.
    FUNCTION FN_LOAD(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_USER_ID         IN VARCHAR2,
        P_RIGHT           IN VARCHAR2,
        P_FT              OUT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE        IN OUT VARCHAR2,
        P_ERR_PARAMS      IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        P_FT.CONTRACT_REF_NO := P_CONTRACT_REF_NO;
        RETURN FTPKS_FTDTRONL_MAIN.FN_MAIN(FTPKS_FTDTRONL_MAIN.C_QUERY, P_FT, P_ERR_CODE, P_ERR_PARAMS)
           AND FTPKS_FTDTRONL_APPROVAL.FN_CHECK_RIGHTS(P_FT, P_USER_ID, P_RIGHT, P_ERR_CODE, P_ERR_PARAMS);
    END FN_LOAD;

    FUNCTION FN_REQUEST(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_REASON          IN VARCHAR2,
        P_KEEP_CHARGES    IN VARCHAR2,
        P_USER_ID         IN VARCHAR2,
        P_ERR_CODE        IN OUT VARCHAR2,
        P_ERR_PARAMS      IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_FT FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
    BEGIN
        IF NOT FN_LOAD(P_CONTRACT_REF_NO, P_USER_ID, 'I', L_FT, P_ERR_CODE, P_ERR_PARAMS) THEN
            RETURN FALSE;
        END IF;
        IF L_FT.PROCESS_STATUS <> 'PROCESSED' THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-030', 'Only a processed transfer can be reversed.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;

        -- One row per transfer; a rejected request is replaced.
        MERGE INTO LABFT_REVERSAL T
        USING (SELECT P_CONTRACT_REF_NO REF FROM DUAL) S
           ON (T.ORIGINAL_CONTRACT_NO = S.REF)
        WHEN MATCHED THEN UPDATE SET
            REVERSAL_REASON = P_REASON, KEEP_CHARGES = NVL(P_KEEP_CHARGES, 'N'),
            REQUESTED_BY = P_USER_ID, REQUESTED_AT = SYSTIMESTAMP, REVERSAL_STATUS = 'REQUESTED',
            APPROVED_BY = NULL, APPROVED_AT = NULL, DECISION_REMARKS = NULL
            WHERE T.REVERSAL_STATUS = 'REJECTED'
        WHEN NOT MATCHED THEN INSERT(ORIGINAL_CONTRACT_NO, REVERSAL_REASON, KEEP_CHARGES, REQUESTED_BY)
            VALUES(P_CONTRACT_REF_NO, P_REASON, NVL(P_KEEP_CHARGES, 'N'), P_USER_ID);
        IF SQL%ROWCOUNT = 0 THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-045', 'The reversal was already requested.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        RETURN TRUE;
    END FN_REQUEST;

    FUNCTION FN_DECIDE(
        P_CONTRACT_REF_NO IN VARCHAR2,
        P_APPROVE         IN BOOLEAN,
        P_REMARKS         IN VARCHAR2,
        P_USER_ID         IN VARCHAR2,
        P_ERR_CODE        IN OUT VARCHAR2,
        P_ERR_PARAMS      IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_FT      FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_REQUEST LABFT_REVERSAL%ROWTYPE;
    BEGIN
        IF NOT FN_LOAD(P_CONTRACT_REF_NO, P_USER_ID, CASE WHEN P_APPROVE THEN 'A' END,
                       L_FT, P_ERR_CODE, P_ERR_PARAMS) THEN
            RETURN FALSE;
        END IF;
        BEGIN
            SELECT *
              INTO L_REQUEST
              FROM LABFT_REVERSAL
             WHERE ORIGINAL_CONTRACT_NO = P_CONTRACT_REF_NO
               AND REVERSAL_STATUS = 'REQUESTED'
               FOR UPDATE WAIT 10;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                    'FT-045', 'No reversal is waiting for approval.', P_ERR_CODE, P_ERR_PARAMS);
        END;
        IF L_REQUEST.REQUESTED_BY = P_USER_ID THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-025', 'Checker must be different from maker.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;

        IF P_APPROVE THEN
            L_FT.CHECKER_ID   := P_USER_ID;
            L_FT.KEEP_CHARGES := L_REQUEST.KEEP_CHARGES;
            IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                       FTPKS_FTDTRONL_MAIN.C_REVERSE, L_FT, P_ERR_CODE, P_ERR_PARAMS) THEN
                RETURN FALSE;
            END IF;
        END IF;
        UPDATE LABFT_REVERSAL
           SET REVERSAL_STATUS = CASE WHEN P_APPROVE THEN 'COMPLETED' ELSE 'REJECTED' END,
               APPROVED_BY = P_USER_ID, APPROVED_AT = SYSTIMESTAMP, DECISION_REMARKS = P_REMARKS
         WHERE REVERSAL_ID = L_REQUEST.REVERSAL_ID;
        RETURN TRUE;
    END FN_DECIDE;

END FTPKS_FTDTRONL_REVERSAL;
/
