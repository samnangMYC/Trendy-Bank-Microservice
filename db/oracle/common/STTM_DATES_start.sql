-- Once: moves the business date of every branch to the last working day on or before today, because no end
-- of day ran while the packages used the server clock. The old rows stay in STTM_DATES_BEFORE_FT.
-- From then on only the end of day (eod/AEPKS_BRANCH_EOD.sql) changes the date.
DECLARE
    L_COUNT NUMBER;
    L_TODAY DATE;
BEGIN
    SELECT COUNT(*) INTO L_COUNT FROM USER_TABLES WHERE TABLE_NAME = 'STTM_DATES_BEFORE_FT';
    IF L_COUNT > 0 THEN
        RETURN;
    END IF;
    EXECUTE IMMEDIATE 'CREATE TABLE STTM_DATES_BEFORE_FT AS SELECT * FROM STTM_DATES';
    FOR R IN (SELECT BRANCH_CODE, TODAY FROM STTM_DATES) LOOP
        L_TODAY := STPKS_BRANCH_DAY.FN_PREV_WORKING_DAY(R.BRANCH_CODE, TRUNC(SYSDATE) + 1);
        IF R.TODAY < L_TODAY THEN
            UPDATE STTM_DATES
               SET PREV_WORKING_DAY = STPKS_BRANCH_DAY.FN_PREV_WORKING_DAY(R.BRANCH_CODE, L_TODAY),
                   TODAY = L_TODAY,
                   NEXT_WORKING_DAY = STPKS_BRANCH_DAY.FN_NEXT_WORKING_DAY(R.BRANCH_CODE, L_TODAY)
             WHERE BRANCH_CODE = R.BRANCH_CODE;
        END IF;
    END LOOP;
    COMMIT;
END;
/
