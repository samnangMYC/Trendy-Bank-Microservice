-- End of day and beginning of day of the branches. The stages are those of FLEXCUBE; the package is ours.
-- The stage of a branch is STTM_BRANCH.END_OF_INPUT, with the constants of common/STPKS_BRANCH_DAY.sql.
-- How a run went is in AETB_EOC_MASTER, _BRANCHES, _RUNCHART and _PROGRAMS, and after it in their _HISTORY.
CREATE OR REPLACE PACKAGE AEPKS_BRANCH_EOD AUTHID DEFINER AS

    -- Takes a branch, or all open branches if P_BRANCH is null, from its present stage to the open stage
    -- of the next working day:
    --   EOTI  No new transactions. Refused while a transfer waits for its checker, a reversal waits for
    --         approval, or debit and credit of the day differ. Contracts on hold and funding exceptions stay.
    --   EOFI  No more accounting entries on this date.
    --   EOD   Writes the texts of the advices, starts the turnover of the day at 0.
    --   DATE  The business date becomes the next working day.
    --   BOD   Autobook: posts the transfers whose value date has come.
    --   EOPD  Archives the entries of the closed day.
    --   TI    The branch is open again.
    -- All branches finish a stage before the next one starts, because transfers between them need both.
    -- On an error the stages before it are kept, P_ERR_CODE and P_ERR_PARAMS say what to do, and the next
    -- call continues there. Commit in both cases. A day is not closed before it has come.
    PROCEDURE PR_RUN(
        P_USER_ID    IN  VARCHAR2,
        P_BRANCH     IN  VARCHAR2 DEFAULT NULL,
        P_ERR_CODE   OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    );

    -- Only the next stage of one branch. P_STAGE is the stage that was reached or that failed.
    PROCEDURE PR_NEXT_STAGE(
        P_USER_ID    IN  VARCHAR2,
        P_BRANCH     IN  VARCHAR2,
        P_STAGE      OUT VARCHAR2,
        P_ERR_CODE   OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    );

END AEPKS_BRANCH_EOD;
/
CREATE OR REPLACE PACKAGE BODY AEPKS_BRANCH_EOD AS

    -- The stages in order, as codes of STTM_BRANCH and as names of the run chart.
    C_CODES CONSTANT VARCHAR2(7) := STPKS_BRANCH_DAY.C_EOTI || STPKS_BRANCH_DAY.C_EOFI || STPKS_BRANCH_DAY.C_EOD
        || STPKS_BRANCH_DAY.C_DATE || STPKS_BRANCH_DAY.C_BOD || STPKS_BRANCH_DAY.C_EOPD || STPKS_BRANCH_DAY.C_INPUT;
    TYPE TY_NAMES IS VARRAY(7) OF VARCHAR2(20);
    C_NAMES CONSTANT TY_NAMES := TY_NAMES('EOTI', 'EOFI', 'EOD', 'DATE', 'BOD', 'EOPD', 'TI');

    E_REFUSED EXCEPTION;

    -- Number of the stage that follows the present one.
    FUNCTION FN_NEXT_STAGE_NO(P_BRANCH IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        RETURN MOD(INSTR(C_CODES, STPKS_BRANCH_DAY.FN_STAGE(P_BRANCH)), 7) + 1;
    END FN_NEXT_STAGE_NO;

    -- One run per branch and day.
    PROCEDURE OPEN_RUN(P_BRANCH IN VARCHAR2, P_USER_ID IN VARCHAR2, P_REF OUT VARCHAR2) IS
        L_TODAY DATE := STPKS_BRANCH_DAY.FN_TODAY(P_BRANCH);
    BEGIN
        SELECT MAX(EOC_REF_NO) INTO P_REF FROM AETB_EOC_BRANCHES WHERE BRANCH_CODE = P_BRANCH;
        IF P_REF IS NOT NULL THEN
            RETURN;
        END IF;
        P_REF := 'EOD' || TO_CHAR(L_TODAY, 'YYYYMMDD') || P_BRANCH;
        INSERT INTO AETB_EOC_MASTER(
            EOC_REF_NO, EOC_SEQ_NO, ACTION_CODE, TARGET_STAGE, INIT_BRANCH, INIT_BY, INIT_DATE, RUN_MODE, EOC_STATUS
        ) VALUES(P_REF, 1, 'EOD', 'TI', P_BRANCH, P_USER_ID, SYSDATE, 'M', 'P');
        INSERT INTO AETB_EOC_BRANCHES(
            BRANCH_CODE, EOC_REF_NO, EOC_SEQ_NO, EOD_DATE, BRANCH_DATE, TARGET_STAGE, RUN_MODE, EOC_STATUS
        ) VALUES(P_BRANCH, P_REF, 1, L_TODAY, L_TODAY, 'TI', 'M', 'P');
    END OPEN_RUN;

    -- Result of one stage: C completed, E error.
    PROCEDURE SAVE_STAGE(
        P_REF IN VARCHAR2, P_BRANCH IN VARCHAR2, P_NO IN NUMBER, P_STATUS IN VARCHAR2,
        P_ERR_CODE IN VARCHAR2, P_ERR_PARAMS IN VARCHAR2
    ) IS
        L_TODAY DATE := STPKS_BRANCH_DAY.FN_TODAY(P_BRANCH);
    BEGIN
        MERGE INTO AETB_EOC_RUNCHART T
        USING (SELECT P_BRANCH BRANCH_CODE, C_NAMES(P_NO) EOC_STAGE FROM DUAL) S
           ON (T.BRANCH_CODE = S.BRANCH_CODE AND T.EOC_STAGE = S.EOC_STAGE)
        WHEN MATCHED THEN UPDATE SET
            RETRY_SEQ_NO = RETRY_SEQ_NO + 1, BRANCH_DATE = L_TODAY, EOC_STAGE_STATUS = P_STATUS,
            ERROR_CODE = P_ERR_CODE, ERROR = P_ERR_PARAMS
        WHEN NOT MATCHED THEN INSERT(
            BRANCH_CODE, EOD_DATE, RETRY_SEQ_NO, BRANCH_DATE, EOC_STAGE_SEQ, EOC_STAGE, EOC_STAGE_STATUS,
            EOC_REF_NO, EOC_SEQ_NO, ERROR_CODE, ERROR
        ) VALUES(
            P_BRANCH, (SELECT EOD_DATE FROM AETB_EOC_BRANCHES WHERE EOC_REF_NO = P_REF AND BRANCH_CODE = P_BRANCH),
            1, L_TODAY, P_NO, S.EOC_STAGE, P_STATUS, P_REF, 1, P_ERR_CODE, P_ERR_PARAMS
        );
        UPDATE AETB_EOC_BRANCHES
           SET BRANCH_DATE = L_TODAY, EOC_STATUS = CASE P_STATUS WHEN 'E' THEN 'E' ELSE 'P' END,
               CURR_STAGE    = CASE P_STATUS WHEN 'C' THEN C_NAMES(P_NO) ELSE CURR_STAGE END,
               RUNNING_STAGE = CASE P_STATUS WHEN 'E' THEN C_NAMES(P_NO) END,
               ERROR_CODE = P_ERR_CODE, ERROR = P_ERR_PARAMS
         WHERE EOC_REF_NO = P_REF AND BRANCH_CODE = P_BRANCH;
    END SAVE_STAGE;

    -- Result of one batch inside a stage.
    PROCEDURE SAVE_BATCH(
        P_REF IN VARCHAR2, P_BRANCH IN VARCHAR2, P_NO IN NUMBER, P_SEQ IN NUMBER, P_BATCH IN VARCHAR2,
        P_START IN DATE, P_RESULT IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO AETB_EOC_PROGRAMS(
            BRANCH_CODE, EOD_DATE, EOC_STAGE_SEQ, EOC_STAGE, EOC_BATCH, EOC_BATCH_SEQ, RETRY_SEQ_NO, BRANCH_DATE,
            EOC_BATCH_STATUS, EOC_REF_NO, EOC_SEQ_NO, ERROR_PARAM, START_TIME, END_TIME
        )
        SELECT P_BRANCH, EOD_DATE, P_NO, C_NAMES(P_NO), P_BATCH, P_SEQ, 1, STPKS_BRANCH_DAY.FN_TODAY(P_BRANCH),
               'C', P_REF, 1, P_RESULT, P_START, SYSDATE
          FROM AETB_EOC_BRANCHES
         WHERE EOC_REF_NO = P_REF AND BRANCH_CODE = P_BRANCH;
    END SAVE_BATCH;

    PROCEDURE CLOSE_RUN(P_REF IN VARCHAR2) IS
    BEGIN
        UPDATE AETB_EOC_MASTER SET EOC_STATUS = 'C' WHERE EOC_REF_NO = P_REF;
        UPDATE AETB_EOC_BRANCHES SET EOC_STATUS = 'C' WHERE EOC_REF_NO = P_REF;
        INSERT INTO AETB_EOC_MASTER_HISTORY SELECT * FROM AETB_EOC_MASTER WHERE EOC_REF_NO = P_REF;
        INSERT INTO AETB_EOC_BRANCHES_HISTORY SELECT * FROM AETB_EOC_BRANCHES WHERE EOC_REF_NO = P_REF;
        INSERT INTO AETB_EOC_RUNCHART_HISTORY(
            BRANCH_CODE, EOC_STAGE, EOD_DATE, RETRY_SEQ_NO, BRANCH_DATE, EOC_STAGE_SEQ, EOC_STAGE_STATUS,
            EOC_REF_NO, EOC_SEQ_NO, SESSION_ID, SERIAL_NO, ERROR_CODE, ERROR_PARAM, ERROR
        )
        SELECT BRANCH_CODE, EOC_STAGE, EOD_DATE, RETRY_SEQ_NO, BRANCH_DATE, EOC_STAGE_SEQ, EOC_STAGE_STATUS,
               EOC_REF_NO, EOC_SEQ_NO, SESSION_ID, SERIAL_NO, ERROR_CODE, ERROR_PARAM, ERROR
          FROM AETB_EOC_RUNCHART WHERE EOC_REF_NO = P_REF;
        INSERT INTO AETB_EOC_PROGRAMS_HISTORY(
            BRANCH_CODE, EOD_DATE, EOC_STAGE_SEQ, EOC_STAGE, EOC_BATCH, EOC_BATCH_SEQ, RETRY_SEQ_NO, BRANCH_DATE,
            EOC_BATCH_STATUS, EOC_REF_NO, EOC_SEQ_NO, SESSION_ID, SERIAL_NO, ERROR_CODE, ERROR_PARAM,
            START_TIME, END_TIME, ERROR, JOB_CODE
        )
        SELECT BRANCH_CODE, EOD_DATE, EOC_STAGE_SEQ, EOC_STAGE, EOC_BATCH, EOC_BATCH_SEQ, RETRY_SEQ_NO, BRANCH_DATE,
               EOC_BATCH_STATUS, EOC_REF_NO, EOC_SEQ_NO, SESSION_ID, SERIAL_NO, ERROR_CODE, ERROR_PARAM,
               START_TIME, END_TIME, ERROR, JOB_CODE
          FROM AETB_EOC_PROGRAMS WHERE EOC_REF_NO = P_REF;
        DELETE FROM AETB_EOC_PROGRAMS WHERE EOC_REF_NO = P_REF;
        DELETE FROM AETB_EOC_RUNCHART WHERE EOC_REF_NO = P_REF;
        DELETE FROM AETB_EOC_BRANCHES WHERE EOC_REF_NO = P_REF;
        DELETE FROM AETB_EOC_MASTER WHERE EOC_REF_NO = P_REF;
    END CLOSE_RUN;

    -- May the branch stop its input? Sets the error if not.
    PROCEDURE CHECK_EOTI(P_BRANCH IN VARCHAR2, P_ERR_CODE OUT VARCHAR2, P_ERR_PARAMS OUT VARCHAR2) IS
        L_TODAY     DATE := STPKS_BRANCH_DAY.FN_TODAY(P_BRANCH);
        L_WAITING   NUMBER;
        L_REVERSALS NUMBER;
        L_DIFF      NUMBER;
    BEGIN
        IF L_TODAY > TRUNC(SYSDATE) THEN
            P_ERR_CODE   := 'EOD-003';
            P_ERR_PARAMS := 'Business date ' || TO_CHAR(L_TODAY, 'YYYY-MM-DD') || ' has not come yet.';
            RETURN;
        END IF;
        SELECT COUNT(CASE M.PROCESS_STATUS WHEN 'CAPTURED' THEN 1 END),
               COUNT(CASE R.REVERSAL_STATUS WHEN 'REQUESTED' THEN 1 END)
          INTO L_WAITING, L_REVERSALS
          FROM FTTB_CONTRACT_MASTER M
          LEFT JOIN LABFT_REVERSAL R ON R.ORIGINAL_CONTRACT_NO = M.CONTRACT_REF_NO
         WHERE M.BRANCH_CODE = P_BRANCH
           AND (M.PROCESS_STATUS = 'CAPTURED' OR R.REVERSAL_STATUS = 'REQUESTED');
        IF L_WAITING + L_REVERSALS > 0 THEN
            P_ERR_CODE   := 'EOD-004';
            P_ERR_PARAMS := L_WAITING || ' transfers and ' || L_REVERSALS
                            || ' reversals wait for a checker. Authorize, reject or delete them first.';
            RETURN;
        END IF;
        SELECT NVL(SUM(CASE DRCR_IND WHEN 'D' THEN LCY_AMOUNT ELSE -LCY_AMOUNT END), 0)
          INTO L_DIFF
          FROM ACTB_DAILY_LOG
         WHERE AC_BRANCH = P_BRANCH
           AND TRN_DT >= L_TODAY
           AND TRN_DT < L_TODAY + 1;
        IF L_DIFF <> 0 THEN
            P_ERR_CODE   := 'EOD-005';
            P_ERR_PARAMS := 'Debit and credit of the day differ by ' || L_DIFF || ' in local currency.';
            RETURN;
        END IF;
    END CHECK_EOTI;

    PROCEDURE RUN_STAGE(
        P_REF IN VARCHAR2, P_BRANCH IN VARCHAR2, P_NO IN NUMBER, P_USER_ID IN VARCHAR2,
        P_ERR_CODE OUT VARCHAR2, P_ERR_PARAMS OUT VARCHAR2
    ) IS
        L_START  DATE := SYSDATE;
        L_COUNT  NUMBER;
        L_FAILED NUMBER;
        L_EOD    DATE;
    BEGIN
        -- First, so that no transfer can start or finish while the stage does its work.
        STPKS_BRANCH_DAY.PR_SET_STAGE(P_BRANCH, SUBSTR(C_CODES, P_NO, 1));
        CASE C_NAMES(P_NO)
            WHEN 'EOTI' THEN
                CHECK_EOTI(P_BRANCH, P_ERR_CODE, P_ERR_PARAMS);
            WHEN 'EOD' THEN
                FTPKS_FTDTRONL_ADVICE.PR_GENERATE(P_BRANCH, L_COUNT);
                SAVE_BATCH(P_REF, P_BRANCH, P_NO, 1, 'FT_ADVICE', L_START, L_COUNT || ' advices');
                L_START := SYSDATE;
                UPDATE STTM_CUST_ACCOUNT
                   SET ACY_TODAY_TOVER_DR = 0, ACY_TODAY_TOVER_CR = 0, LCY_TODAY_TOVER_DR = 0, LCY_TODAY_TOVER_CR = 0
                 WHERE BRANCH_CODE = P_BRANCH
                   AND (ACY_TODAY_TOVER_DR <> 0 OR ACY_TODAY_TOVER_CR <> 0
                        OR LCY_TODAY_TOVER_DR <> 0 OR LCY_TODAY_TOVER_CR <> 0);
                SAVE_BATCH(P_REF, P_BRANCH, P_NO, 2, 'AC_TURNOVER', L_START, SQL%ROWCOUNT || ' accounts');
            WHEN 'DATE' THEN
                STPKS_BRANCH_DAY.PR_NEXT_DATE(P_BRANCH, P_USER_ID);
            WHEN 'BOD' THEN
                FTPKS_FTDTRONL_AUTOBOOK.PR_RUN(P_BRANCH, L_COUNT, L_FAILED);
                SAVE_BATCH(P_REF, P_BRANCH, P_NO, 1, 'FT_AUTOBOOK', L_START,
                           L_COUNT || ' posted, ' || L_FAILED || ' still waiting');
            WHEN 'EOPD' THEN
                SELECT EOD_DATE INTO L_EOD FROM AETB_EOC_BRANCHES WHERE EOC_REF_NO = P_REF AND BRANCH_CODE = P_BRANCH;
                ACPKS_FTDTRONL.PR_EOD_ARCHIVE(L_EOD, P_BRANCH);
                SAVE_BATCH(P_REF, P_BRANCH, P_NO, 1, 'AC_ARCHIVE', L_START, NULL);
            ELSE
                NULL;
        END CASE;
    END RUN_STAGE;

    FUNCTION FN_CHECK(
        P_USER_ID IN VARCHAR2, P_BRANCH IN VARCHAR2, P_ERR_CODE OUT VARCHAR2, P_ERR_PARAMS OUT VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        IF NOT SMPKS_USER.FN_IS_ACTIVE(P_USER_ID) OR NOT SMPKS_USER.FN_MAY_USE_BRANCH(P_USER_ID, P_BRANCH) THEN
            P_ERR_CODE   := 'EOD-001';
            P_ERR_PARAMS := 'User is not an active user of branch ' || P_BRANCH || '.';
            RETURN FALSE;
        END IF;
        IF STPKS_BRANCH_DAY.FN_TODAY(P_BRANCH) IS NULL THEN
            P_ERR_CODE   := 'EOD-002';
            P_ERR_PARAMS := 'Branch ' || P_BRANCH || ' has no business date.';
            RETURN FALSE;
        END IF;
        RETURN TRUE;
    END FN_CHECK;

    PROCEDURE PR_NEXT_STAGE(
        P_USER_ID    IN  VARCHAR2,
        P_BRANCH     IN  VARCHAR2,
        P_STAGE      OUT VARCHAR2,
        P_ERR_CODE   OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) IS
        L_REF VARCHAR2(16);
        L_NO  NUMBER;
    BEGIN
        IF NOT FN_CHECK(P_USER_ID, P_BRANCH, P_ERR_CODE, P_ERR_PARAMS) THEN
            RETURN;
        END IF;
        -- Two people cannot run the same stage: the second one waits here and then does the next one.
        LOCK TABLE STTM_DATES IN EXCLUSIVE MODE WAIT 60;
        OPEN_RUN(P_BRANCH, P_USER_ID, L_REF);
        L_NO    := FN_NEXT_STAGE_NO(P_BRANCH);
        P_STAGE := C_NAMES(L_NO);

        SAVEPOINT SP_EOD_STAGE;
        BEGIN
            RUN_STAGE(L_REF, P_BRANCH, L_NO, P_USER_ID, P_ERR_CODE, P_ERR_PARAMS);
            IF P_ERR_CODE IS NOT NULL THEN
                RAISE E_REFUSED;
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                P_ERR_CODE   := NVL(P_ERR_CODE, 'EOD-999');
                P_ERR_PARAMS := NVL(P_ERR_PARAMS, SQLERRM);
                ROLLBACK TO SP_EOD_STAGE;
                SAVE_STAGE(L_REF, P_BRANCH, L_NO, 'E', P_ERR_CODE, P_ERR_PARAMS);
                RETURN;
        END;
        SAVE_STAGE(L_REF, P_BRANCH, L_NO, 'C', NULL, NULL);
        IF P_STAGE = 'TI' THEN
            CLOSE_RUN(L_REF);
        END IF;
    END PR_NEXT_STAGE;

    PROCEDURE PR_RUN(
        P_USER_ID    IN  VARCHAR2,
        P_BRANCH     IN  VARCHAR2 DEFAULT NULL,
        P_ERR_CODE   OUT VARCHAR2,
        P_ERR_PARAMS OUT VARCHAR2
    ) IS
        TYPE TY_BRANCHES IS TABLE OF VARCHAR2(3);
        L_BRANCHES TY_BRANCHES;
        L_STAGE    VARCHAR2(20);
    BEGIN
        SELECT BRANCH_CODE
          BULK COLLECT INTO L_BRANCHES
          FROM STTM_BRANCH
         WHERE BRANCH_CODE = NVL(P_BRANCH, BRANCH_CODE)
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A'
         ORDER BY BRANCH_CODE;
        IF L_BRANCHES.COUNT = 0 THEN
            P_ERR_CODE   := 'EOD-002';
            P_ERR_PARAMS := 'There is no open branch ' || P_BRANCH || '.';
            RETURN;
        END IF;
        FOR I IN 1 .. L_BRANCHES.COUNT LOOP
            IF NOT FN_CHECK(P_USER_ID, L_BRANCHES(I), P_ERR_CODE, P_ERR_PARAMS) THEN
                RETURN;
            END IF;
        END LOOP;

        -- A branch that is further than the others, from an earlier run, waits for them.
        FOR N IN 1 .. C_NAMES.COUNT LOOP
            FOR I IN 1 .. L_BRANCHES.COUNT LOOP
                IF FN_NEXT_STAGE_NO(L_BRANCHES(I)) = N THEN
                    PR_NEXT_STAGE(P_USER_ID, L_BRANCHES(I), L_STAGE, P_ERR_CODE, P_ERR_PARAMS);
                    IF P_ERR_CODE IS NOT NULL THEN
                        P_ERR_PARAMS := 'Branch ' || L_BRANCHES(I) || ', stage ' || L_STAGE || ': ' || P_ERR_PARAMS;
                        RETURN;
                    END IF;
                END IF;
            END LOOP;
        END LOOP;
    END PR_RUN;

END AEPKS_BRANCH_EOD;
/
