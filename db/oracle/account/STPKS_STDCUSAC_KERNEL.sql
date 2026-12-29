CREATE OR REPLACE PACKAGE STPKS_STDCUSAC_KERNEL AS


    FUNCTION FN_POST_BUILD_TYPE_STRUCTURE (
        P_BRANCH_CODE   IN VARCHAR2,
        P_CUST_NO       IN VARCHAR2,
        P_ACCOUNT_CLASS IN VARCHAR2,
        P_CCY           IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_PRE_CHECK_MANDATORY (
        P_BRANCH_CODE   IN VARCHAR2,
        P_CUST_NO       IN VARCHAR2,
        P_ACCOUNT_CLASS IN VARCHAR2,
        P_CCY           IN VARCHAR2,
        P_MAKER_ID      IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_POST_CHECK_MANDATORY (
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_PRE_DEFAULT_AND_VALIDATE (
        P_BRANCH_CODE   IN VARCHAR2,
        P_CUST_NO       IN VARCHAR2,
        P_ACCOUNT_CLASS IN VARCHAR2,
        P_CCY           IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_POST_DEFAULT_AND_VALIDATE (
        P_CUST_NO       IN VARCHAR2,
        P_ACCOUNT_CLASS IN VARCHAR2,
        P_CCY           IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_PRE_UPLOAD_DB (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_MAKER_ID      IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_POST_UPLOAD_DB (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_PRE_QUERY (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_POST_QUERY (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

    FUNCTION FN_VALIDATE_AUTHORIZATION (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_CHECKER_ID    IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN;

END STPKS_STDCUSAC_KERNEL;
/
CREATE OR REPLACE PACKAGE BODY STPKS_STDCUSAC_KERNEL AS


    FUNCTION FN_POST_BUILD_TYPE_STRUCTURE (
        P_BRANCH_CODE   IN VARCHAR2,
        P_CUST_NO       IN VARCHAR2,
        P_ACCOUNT_CLASS IN VARCHAR2,
        P_CCY           IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;
        -- In a real generated function, this stage maps screen/TS data to
        -- the function-specific PL/SQL composite structure. This lab passes
        -- scalar parameters, so no conversion is required.
        RETURN TRUE;
    END FN_POST_BUILD_TYPE_STRUCTURE;


    FUNCTION FN_PRE_CHECK_MANDATORY (
        P_BRANCH_CODE   IN VARCHAR2,
        P_CUST_NO       IN VARCHAR2,
        P_ACCOUNT_CLASS IN VARCHAR2,
        P_CCY           IN VARCHAR2,
        P_MAKER_ID      IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        IF TRIM(P_BRANCH_CODE) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-001';
            P_ERROR_MESSAGE := 'Branch code is mandatory.';
            RETURN FALSE;
        ELSIF LENGTH(TRIM(P_BRANCH_CODE)) <> 3 THEN
            P_ERROR_CODE := 'ST-AC-002';
            P_ERROR_MESSAGE := 'Branch code must contain exactly 3 characters in this lab.';
            RETURN FALSE;
        ELSIF TRIM(P_CUST_NO) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-003';
            P_ERROR_MESSAGE := 'Customer number is mandatory.';
            RETURN FALSE;
        ELSIF TRIM(P_ACCOUNT_CLASS) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-004';
            P_ERROR_MESSAGE := 'Account class is mandatory.';
            RETURN FALSE;
        ELSIF TRIM(P_CCY) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-005';
            P_ERROR_MESSAGE := 'Account currency is mandatory.';
            RETURN FALSE;
        ELSIF LENGTH(TRIM(P_CCY)) <> 3 THEN
            P_ERROR_CODE := 'ST-AC-006';
            P_ERROR_MESSAGE := 'Currency must contain exactly 3 characters.';
            RETURN FALSE;
        ELSIF TRIM(P_MAKER_ID) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-007';
            P_ERROR_MESSAGE := 'Maker ID is mandatory.';
            RETURN FALSE;
        END IF;

        RETURN TRUE;
    END FN_PRE_CHECK_MANDATORY;


    FUNCTION FN_POST_CHECK_MANDATORY (
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;
        RETURN TRUE;
    END FN_POST_CHECK_MANDATORY;


    FUNCTION FN_PRE_DEFAULT_AND_VALIDATE (
        P_BRANCH_CODE   IN VARCHAR2,
        P_CUST_NO       IN VARCHAR2,
        P_ACCOUNT_CLASS IN VARCHAR2,
        P_CCY           IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        -- Placeholder for pre-system defaults. Keep this stage lightweight.
        -- Business eligibility checks are performed in POST_DEFAULT_AND_VALIDATE.
        RETURN TRUE;
    END FN_PRE_DEFAULT_AND_VALIDATE;


    FUNCTION FN_POST_DEFAULT_AND_VALIDATE (
        P_CUST_NO       IN VARCHAR2,
        P_ACCOUNT_CLASS IN VARCHAR2,
        P_CCY           IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
        V_COUNT NUMBER;
        V_RECORD_STAT CHAR(1);
        V_AUTH_STAT CHAR(1);
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        BEGIN
            SELECT RECORD_STAT, AUTH_STAT
              INTO V_RECORD_STAT, V_AUTH_STAT
              FROM STTM_CUSTOMER
             WHERE CUST_NO = TRIM(P_CUST_NO);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                P_ERROR_CODE := 'ST-AC-010';
                P_ERROR_MESSAGE := 'Customer does not exist.';
                RETURN FALSE;
        END;

        IF V_RECORD_STAT <> 'O' OR V_AUTH_STAT <> 'A' THEN
            P_ERROR_CODE := 'ST-AC-011';
            P_ERROR_MESSAGE := 'Customer is not open and authorized.';
            RETURN FALSE;
        END IF;

        BEGIN
            SELECT RECORD_STAT, AUTH_STAT
              INTO V_RECORD_STAT, V_AUTH_STAT
              FROM STTM_ACCOUNT_CLASS
             WHERE ACCOUNT_CLASS = TRIM(P_ACCOUNT_CLASS);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                P_ERROR_CODE := 'ST-AC-012';
                P_ERROR_MESSAGE := 'Account class does not exist.';
                RETURN FALSE;
        END;

        IF V_RECORD_STAT <> 'O' OR V_AUTH_STAT <> 'A' THEN
            P_ERROR_CODE := 'ST-AC-013';
            P_ERROR_MESSAGE := 'Account class is not open and authorized.';
            RETURN FALSE;
        END IF;

        SELECT COUNT(*)
          INTO V_COUNT
          FROM STTM_ACCOUNT_CLASS_CCY
         WHERE ACCOUNT_CLASS = TRIM(P_ACCOUNT_CLASS)
           AND CCY = UPPER(TRIM(P_CCY))
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A';

        IF V_COUNT = 0 THEN
            P_ERROR_CODE := 'ST-AC-014';
            P_ERROR_MESSAGE := 'Currency is not configured as an authorized currency for this account class.';
            RETURN FALSE;
        END IF;

        RETURN TRUE;
    END FN_POST_DEFAULT_AND_VALIDATE;


    FUNCTION FN_PRE_UPLOAD_DB (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_MAKER_ID      IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
        V_COUNT NUMBER;
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        IF TRIM(P_ACCOUNT_NO) IS NULL OR TRIM(P_MAKER_ID) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-020';
            P_ERROR_MESSAGE := 'Account number and maker ID are required before upload.';
            RETURN FALSE;
        END IF;

        SELECT COUNT(*)
          INTO V_COUNT
          FROM STTM_CUST_ACCOUNT
         WHERE CUST_AC_NO = TRIM(P_ACCOUNT_NO);

        IF V_COUNT > 0 THEN
            P_ERROR_CODE := 'ST-AC-021';
            P_ERROR_MESSAGE := 'Generated account number already exists.';
            RETURN FALSE;
        END IF;

        RETURN TRUE;
    END FN_PRE_UPLOAD_DB;


    FUNCTION FN_POST_UPLOAD_DB (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
        V_COUNT NUMBER;
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        SELECT COUNT(*)
          INTO V_COUNT
          FROM STTM_CUST_ACCOUNT
         WHERE CUST_AC_NO = TRIM(P_ACCOUNT_NO)
           AND AUTH_STAT = 'U'
           AND ACCOUNT_STATUS = 'PENDING';

        IF V_COUNT <> 1 THEN
            P_ERROR_CODE := 'ST-AC-022';
            P_ERROR_MESSAGE := 'Uploaded account request could not be verified.';
            RETURN FALSE;
        END IF;

        RETURN TRUE;
    END FN_POST_UPLOAD_DB;


    FUNCTION FN_PRE_QUERY (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        IF TRIM(P_ACCOUNT_NO) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-030';
            P_ERROR_MESSAGE := 'Account number is required for inquiry.';
            RETURN FALSE;
        END IF;

        RETURN TRUE;
    END FN_PRE_QUERY;


    FUNCTION FN_POST_QUERY (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;
        RETURN TRUE;
    END FN_POST_QUERY;


    FUNCTION FN_VALIDATE_AUTHORIZATION (
        P_ACCOUNT_NO    IN VARCHAR2,
        P_CHECKER_ID    IN VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) RETURN BOOLEAN IS
        V_MAKER_ID STTM_CUST_ACCOUNT.MAKER_ID%TYPE;
        V_AUTH_STAT STTM_CUST_ACCOUNT.AUTH_STAT%TYPE;
        V_ACCOUNT_STATUS STTM_CUST_ACCOUNT.ACCOUNT_STATUS%TYPE;
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        IF TRIM(P_CHECKER_ID) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-040';
            P_ERROR_MESSAGE := 'Checker ID is mandatory.';
            RETURN FALSE;
        END IF;

        BEGIN
            SELECT MAKER_ID, AUTH_STAT, ACCOUNT_STATUS
              INTO V_MAKER_ID, V_AUTH_STAT, V_ACCOUNT_STATUS
              FROM STTM_CUST_ACCOUNT
             WHERE CUST_AC_NO = TRIM(P_ACCOUNT_NO)
               AND RECORD_STAT = 'O';
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                P_ERROR_CODE := 'ST-AC-041';
                P_ERROR_MESSAGE := 'Account request does not exist or is not open.';
                RETURN FALSE;
        END;

        IF V_AUTH_STAT <> 'U' OR V_ACCOUNT_STATUS <> 'PENDING' THEN
            P_ERROR_CODE := 'ST-AC-042';
            P_ERROR_MESSAGE := 'Account is not awaiting authorization.';
            RETURN FALSE;
        END IF;

        IF UPPER(TRIM(V_MAKER_ID)) = UPPER(TRIM(P_CHECKER_ID)) THEN
            P_ERROR_CODE := 'ST-AC-043';
            P_ERROR_MESSAGE := 'Maker and checker must be different users.';
            RETURN FALSE;
        END IF;

        RETURN TRUE;
    END FN_VALIDATE_AUTHORIZATION;

END STPKS_STDCUSAC_KERNEL;
/
