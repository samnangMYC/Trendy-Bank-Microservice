-- Posts the approved transfers whose value date has come. Runs in the beginning of day. FLEXCUBE calls
-- this batch Autobook; the package name is ours.
CREATE OR REPLACE PACKAGE FTPKS_FTDTRONL_AUTOBOOK AS

    -- P_BRANCH: branch of the transfers. A transfer that fails keeps waiting, with a FAILED event that
    -- tells why, and does not stop the others. Running it again posts nothing twice. The caller commits.
    PROCEDURE PR_RUN(
        P_BRANCH  IN  VARCHAR2,
        P_POSTED  OUT NUMBER,
        P_WAITING OUT NUMBER    -- No money in the account, or an error
    );

END FTPKS_FTDTRONL_AUTOBOOK;
/
CREATE OR REPLACE PACKAGE BODY FTPKS_FTDTRONL_AUTOBOOK AS

    PROCEDURE PR_RUN(
        P_BRANCH  IN  VARCHAR2,
        P_POSTED  OUT NUMBER,
        P_WAITING OUT NUMBER
    ) IS
        TYPE TY_REFS IS TABLE OF VARCHAR2(16);
        L_REFS       TY_REFS;
        L_FT         FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_ERR_CODE   VARCHAR2(4000);
        L_ERR_PARAMS VARCHAR2(4000);
        L_EVENT_NO   NUMBER;
    BEGIN
        P_POSTED  := 0;
        P_WAITING := 0;
        SELECT CONTRACT_REF_NO
          BULK COLLECT INTO L_REFS
          FROM FTTB_CONTRACT_MASTER
         WHERE PROCESS_STATUS = 'PENDING_RELEASE'
           AND BRANCH_CODE = P_BRANCH
           AND VALUE_DATE <= STPKS_BRANCH_DAY.FN_TODAY(P_BRANCH)
         ORDER BY VALUE_DATE, CONTRACT_REF_NO;

        FOR I IN 1 .. L_REFS.COUNT LOOP
            L_FT                 := NULL;
            L_FT.CONTRACT_REF_NO := L_REFS(I);
            L_FT.CHECKER_ID      := FTPKS_FTDTRONL_UTILS.C_SYSTEM_USER;
            IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                       FTPKS_FTDTRONL_MAIN.C_RELEASE, L_FT, L_ERR_CODE, L_ERR_PARAMS) THEN
                L_EVENT_NO := FTPKS_FTDTRONL_UTILS.FN_LOG_EVENT(
                    L_REFS(I), 'LIQD', FTPKS_FTDTRONL_UTILS.C_SYSTEM_USER,
                    L_ERR_CODE || ' ' || L_ERR_PARAMS, P_FAILED => TRUE);
                P_WAITING := P_WAITING + 1;
            ELSIF L_FT.PROCESS_STATUS = 'PROCESSED' THEN
                P_POSTED := P_POSTED + 1;
            ELSE
                P_WAITING := P_WAITING + 1;
            END IF;
        END LOOP;
    END PR_RUN;

END FTPKS_FTDTRONL_AUTOBOOK;
/
