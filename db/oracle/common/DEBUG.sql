CREATE OR REPLACE PACKAGE DEBUG AS


    PROCEDURE PR_DEBUG(
        P_MODULE      IN VARCHAR2,
        P_MESSAGE     IN VARCHAR2,
        P_USER_ID     IN VARCHAR2,
        P_BRANCH_CODE IN VARCHAR2 DEFAULT NULL
    );

END DEBUG;
/
CREATE OR REPLACE PACKAGE BODY DEBUG AS


    FUNCTION FN_IS_DEBUG_ENABLED(
        P_MODULE      IN VARCHAR2,
        P_USER_ID     IN VARCHAR2,
        P_BRANCH_CODE IN VARCHAR2
    ) RETURN BOOLEAN
    IS
        L_MODULE_DEBUG       CSTB_DEBUG.DEBUG%TYPE;
        L_MODULE_BRANCH      CSTB_DEBUG.BRANCH_CODE%TYPE;
        L_USER_CONFIG_COUNT  NUMBER;
        L_USER_DEBUG_COUNT   NUMBER;

    BEGIN

        -- 1. Check module-level debug configuration
        SELECT DEBUG, BRANCH_CODE
          INTO L_MODULE_DEBUG, L_MODULE_BRANCH
          FROM CSTB_DEBUG
         WHERE MODULE = UPPER(TRIM(P_MODULE))
           AND RECORD_STAT = 'O';

        IF L_MODULE_DEBUG <> 'Y' THEN
            RETURN FALSE;
        END IF;


        -- 2. Check branch restriction
        IF L_MODULE_BRANCH IS NOT NULL THEN

            IF NVL(UPPER(TRIM(P_BRANCH_CODE)), '#') <>
               UPPER(TRIM(L_MODULE_BRANCH))
            THEN
                RETURN FALSE;
            END IF;

        END IF;


        -- 3. Check whether active user configurations exist
        SELECT COUNT(*)
          INTO L_USER_CONFIG_COUNT
          FROM CSTB_DEBUG_USERS
         WHERE MODULE = UPPER(TRIM(P_MODULE))
           AND RECORD_STAT = 'O';


        -- 4. If user configurations exist, require an enabled user
        IF L_USER_CONFIG_COUNT > 0 THEN

            SELECT COUNT(*)
              INTO L_USER_DEBUG_COUNT
              FROM CSTB_DEBUG_USERS
             WHERE MODULE = UPPER(TRIM(P_MODULE))
               AND UPPER(TRIM(USER_ID)) = UPPER(TRIM(P_USER_ID))
               AND DEBUG = 'Y'
               AND RECORD_STAT = 'O';

            IF L_USER_DEBUG_COUNT = 0 THEN
                RETURN FALSE;
            END IF;

        END IF;

        RETURN TRUE;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN FALSE;

        WHEN OTHERS THEN
            RETURN FALSE;

    END FN_IS_DEBUG_ENABLED;


    PROCEDURE PR_DEBUG(
        P_MODULE      IN VARCHAR2,
        P_MESSAGE     IN VARCHAR2,
        P_USER_ID     IN VARCHAR2,
        P_BRANCH_CODE IN VARCHAR2 DEFAULT NULL
    )
    IS
    BEGIN

        IF FN_IS_DEBUG_ENABLED(
            P_MODULE      => P_MODULE,
            P_USER_ID     => P_USER_ID,
            P_BRANCH_CODE => P_BRANCH_CODE
        )
        THEN

            DBMS_OUTPUT.PUT_LINE(
                TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS.FF3')
                || ' ['
                || UPPER(P_MODULE)
                || '] ['
                || P_USER_ID
                || '] '
                || P_MESSAGE
            );

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            NULL;

    END PR_DEBUG;

END DEBUG;
/
