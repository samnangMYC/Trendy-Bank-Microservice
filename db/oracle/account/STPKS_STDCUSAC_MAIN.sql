CREATE OR REPLACE PACKAGE STPKS_STDCUSAC_MAIN AS


    PROCEDURE PR_OPEN_ACCOUNT (
        P_BRANCH_CODE   IN  VARCHAR2,
        P_CUST_NO       IN  VARCHAR2,
        P_ACCOUNT_CLASS IN  VARCHAR2,
        P_CCY           IN  VARCHAR2,
        P_AC_DESC       IN  VARCHAR2,
        P_MAKER_ID      IN  VARCHAR2,
        P_ACCOUNT_NO    OUT VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    );

    PROCEDURE PR_AUTHORIZE_ACCOUNT (
        P_ACCOUNT_NO    IN  VARCHAR2,
        P_CHECKER_ID    IN  VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    );

    PROCEDURE PR_REJECT_ACCOUNT (
        P_ACCOUNT_NO    IN  VARCHAR2,
        P_CHECKER_ID    IN  VARCHAR2,
        P_REJECT_REASON IN  VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    );

    PROCEDURE PR_QUERY_ACCOUNT (
        P_ACCOUNT_NO    IN  VARCHAR2,
        P_RESULT        OUT SYS_REFCURSOR,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    );

END STPKS_STDCUSAC_MAIN;
/
CREATE OR REPLACE PACKAGE BODY STPKS_STDCUSAC_MAIN AS


    PROCEDURE PR_OPEN_ACCOUNT (
        P_BRANCH_CODE   IN  VARCHAR2,
        P_CUST_NO       IN  VARCHAR2,
        P_ACCOUNT_CLASS IN  VARCHAR2,
        P_CCY           IN  VARCHAR2,
        P_AC_DESC       IN  VARCHAR2,
        P_MAKER_ID      IN  VARCHAR2,
        P_ACCOUNT_NO    OUT VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) IS
        V_OK BOOLEAN;
        V_ACCOUNT_NO VARCHAR2(20);
    BEGIN
        P_ACCOUNT_NO := NULL;
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        -- Stage 0: POST_BUILD_TYPE_STRUCTURE hook.
        V_OK := STPKS_STDCUSAC_KERNEL.FN_POST_BUILD_TYPE_STRUCTURE(
            P_BRANCH_CODE, P_CUST_NO, P_ACCOUNT_CLASS, P_CCY,
            P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        -- Stage 1: PRE_CHECK_MANDATORY hook.
        V_OK := STPKS_STDCUSAC_KERNEL.FN_PRE_CHECK_MANDATORY(
            P_BRANCH_CODE, P_CUST_NO, P_ACCOUNT_CLASS, P_CCY, P_MAKER_ID,
            P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        -- Stage 2: Standard mandatory checks would run here in a generated MAIN.
        -- Stage 3: POST_CHECK_MANDATORY hook.
        V_OK := STPKS_STDCUSAC_KERNEL.FN_POST_CHECK_MANDATORY(
            P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        -- Stage 4: PRE_DEFAULT_AND_VALIDATE hook.
        V_OK := STPKS_STDCUSAC_KERNEL.FN_PRE_DEFAULT_AND_VALIDATE(
            P_BRANCH_CODE, P_CUST_NO, P_ACCOUNT_CLASS, P_CCY,
            P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        -- Stage 5: Standard defaults/validations would run here.
        -- Stage 6: POST_DEFAULT_AND_VALIDATE hook contains business validation.
        V_OK := STPKS_STDCUSAC_KERNEL.FN_POST_DEFAULT_AND_VALIDATE(
            P_CUST_NO, P_ACCOUNT_CLASS, P_CCY,
            P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        -- Lab account-number format: 3-character branch + 9-digit sequence.
        V_ACCOUNT_NO := TRIM(P_BRANCH_CODE) ||
                        LPAD(TO_CHAR(LAB_SEQ_CUST_AC_NO.NEXTVAL), 9, '0');

        -- Stage 7: PRE_UPLOAD_DB hook.
        V_OK := STPKS_STDCUSAC_KERNEL.FN_PRE_UPLOAD_DB(
            V_ACCOUNT_NO, P_MAKER_ID, P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        SAVEPOINT STDCUSAC_OPEN_SP;

        -- Stage 8: Standard upload logic (lab implementation).
        INSERT INTO STTM_CUST_ACCOUNT (
            CUST_AC_NO, BRANCH_CODE, CUST_NO, ACCOUNT_CLASS, CCY,
            AC_DESC, ACCOUNT_STATUS, RECORD_STAT, AUTH_STAT,
            MAKER_ID, MAKER_DT_STAMP, MOD_NO
        ) VALUES (
            V_ACCOUNT_NO, TRIM(P_BRANCH_CODE), TRIM(P_CUST_NO),
            TRIM(P_ACCOUNT_CLASS), UPPER(TRIM(P_CCY)),
            SUBSTR(TRIM(P_AC_DESC), 1, 120),
            'PENDING', 'O', 'U', TRIM(P_MAKER_ID), SYSTIMESTAMP, 1
        );

        -- Stage 9: POST_UPLOAD_DB hook.
        V_OK := STPKS_STDCUSAC_KERNEL.FN_POST_UPLOAD_DB(
            V_ACCOUNT_NO, P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN
            ROLLBACK TO STDCUSAC_OPEN_SP;
            P_ACCOUNT_NO := NULL;
            RETURN;
        END IF;

        P_ACCOUNT_NO := V_ACCOUNT_NO;
        P_ERROR_CODE := 'ST-AC-000';
        P_ERROR_MESSAGE := 'Account request created and is pending authorization.';

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO STDCUSAC_OPEN_SP;
            P_ACCOUNT_NO := NULL;
            P_ERROR_CODE := 'ST-AC-090';
            P_ERROR_MESSAGE := 'Duplicate account number or unique-key conflict.';
        WHEN OTHERS THEN
            BEGIN
                ROLLBACK TO STDCUSAC_OPEN_SP;
            EXCEPTION
                WHEN OTHERS THEN NULL;
            END;
            P_ACCOUNT_NO := NULL;
            P_ERROR_CODE := 'ST-AC-999';
            P_ERROR_MESSAGE := SUBSTR(SQLERRM, 1, 500);
    END PR_OPEN_ACCOUNT;


    PROCEDURE PR_AUTHORIZE_ACCOUNT (
        P_ACCOUNT_NO    IN  VARCHAR2,
        P_CHECKER_ID    IN  VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) IS
        V_OK BOOLEAN;
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        V_OK := STPKS_STDCUSAC_KERNEL.FN_VALIDATE_AUTHORIZATION(
            P_ACCOUNT_NO, P_CHECKER_ID, P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        -- Recheck pending state in the UPDATE to protect against concurrent checkers.
        UPDATE STTM_CUST_ACCOUNT
           SET AUTH_STAT = 'A',
               ACCOUNT_STATUS = 'ACTIVE',
               CHECKER_ID = TRIM(P_CHECKER_ID),
               CHECKER_DT_STAMP = SYSTIMESTAMP,
               MOD_NO = MOD_NO + 1
         WHERE CUST_AC_NO = TRIM(P_ACCOUNT_NO)
           AND AUTH_STAT = 'U'
           AND ACCOUNT_STATUS = 'PENDING'
           AND RECORD_STAT = 'O'
           AND UPPER(MAKER_ID) <> UPPER(TRIM(P_CHECKER_ID));

        IF SQL%ROWCOUNT <> 1 THEN
            P_ERROR_CODE := 'ST-AC-044';
            P_ERROR_MESSAGE := 'Account request changed or was authorized by another session.';
            RETURN;
        END IF;

        P_ERROR_CODE := 'ST-AC-000';
        P_ERROR_MESSAGE := 'Account request authorized successfully.';

    EXCEPTION
        WHEN OTHERS THEN
            P_ERROR_CODE := 'ST-AC-999';
            P_ERROR_MESSAGE := SUBSTR(SQLERRM, 1, 500);
    END PR_AUTHORIZE_ACCOUNT;


    PROCEDURE PR_REJECT_ACCOUNT (
        P_ACCOUNT_NO    IN  VARCHAR2,
        P_CHECKER_ID    IN  VARCHAR2,
        P_REJECT_REASON IN  VARCHAR2,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) IS
        V_OK BOOLEAN;
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        IF TRIM(P_REJECT_REASON) IS NULL THEN
            P_ERROR_CODE := 'ST-AC-050';
            P_ERROR_MESSAGE := 'Rejection reason is mandatory.';
            RETURN;
        END IF;

        V_OK := STPKS_STDCUSAC_KERNEL.FN_VALIDATE_AUTHORIZATION(
            P_ACCOUNT_NO, P_CHECKER_ID, P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        UPDATE STTM_CUST_ACCOUNT
           SET AUTH_STAT = 'R',
               ACCOUNT_STATUS = 'REJECTED',
               CHECKER_ID = TRIM(P_CHECKER_ID),
               CHECKER_DT_STAMP = SYSTIMESTAMP,
               AUTH_REMARKS = SUBSTR(TRIM(P_REJECT_REASON), 1, 500),
               MOD_NO = MOD_NO + 1
         WHERE CUST_AC_NO = TRIM(P_ACCOUNT_NO)
           AND AUTH_STAT = 'U'
           AND ACCOUNT_STATUS = 'PENDING'
           AND RECORD_STAT = 'O'
           AND UPPER(MAKER_ID) <> UPPER(TRIM(P_CHECKER_ID));

        IF SQL%ROWCOUNT <> 1 THEN
            P_ERROR_CODE := 'ST-AC-051';
            P_ERROR_MESSAGE := 'Account request changed or was rejected by another session.';
            RETURN;
        END IF;

        P_ERROR_CODE := 'ST-AC-000';
        P_ERROR_MESSAGE := 'Account request rejected.';

    EXCEPTION
        WHEN OTHERS THEN
            P_ERROR_CODE := 'ST-AC-999';
            P_ERROR_MESSAGE := SUBSTR(SQLERRM, 1, 500);
    END PR_REJECT_ACCOUNT;


    PROCEDURE PR_QUERY_ACCOUNT (
        P_ACCOUNT_NO    IN  VARCHAR2,
        P_RESULT        OUT SYS_REFCURSOR,
        P_ERROR_CODE    OUT VARCHAR2,
        P_ERROR_MESSAGE OUT VARCHAR2
    ) IS
        V_OK BOOLEAN;
    BEGIN
        P_ERROR_CODE := NULL;
        P_ERROR_MESSAGE := NULL;

        V_OK := STPKS_STDCUSAC_KERNEL.FN_PRE_QUERY(
            P_ACCOUNT_NO, P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN RETURN; END IF;

        OPEN P_RESULT FOR
            SELECT CUST_AC_NO,
                   BRANCH_CODE,
                   CUST_NO,
                   ACCOUNT_CLASS,
                   CCY,
                   AC_DESC,
                   ACCOUNT_STATUS,
                   RECORD_STAT,
                   AUTH_STAT,
                   MAKER_ID,
                   MAKER_DT_STAMP,
                   CHECKER_ID,
                   CHECKER_DT_STAMP,
                   AUTH_REMARKS,
                   MOD_NO
              FROM STTM_CUST_ACCOUNT
             WHERE CUST_AC_NO = TRIM(P_ACCOUNT_NO);

        V_OK := STPKS_STDCUSAC_KERNEL.FN_POST_QUERY(
            P_ACCOUNT_NO, P_ERROR_CODE, P_ERROR_MESSAGE
        );
        IF NOT V_OK THEN
            CLOSE P_RESULT;
            RETURN;
        END IF;

        P_ERROR_CODE := 'ST-AC-000';
        P_ERROR_MESSAGE := 'Account inquiry executed. An empty cursor means no matching account was found.';

    EXCEPTION
        WHEN OTHERS THEN
            P_ERROR_CODE := 'ST-AC-999';
            P_ERROR_MESSAGE := SUBSTR(SQLERRM, 1, 500);
    END PR_QUERY_ACCOUNT;

END STPKS_STDCUSAC_MAIN;
/
