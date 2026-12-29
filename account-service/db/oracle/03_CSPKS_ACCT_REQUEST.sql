-- Maker-checker requests on accounts (CSTM_ACCT_SERVICE_REQ), the same for every function.
CREATE OR REPLACE PACKAGE CSPKS_ACCT_REQUEST AUTHID DEFINER
    ACCESSIBLE BY (PACKAGE PKG_ACCOUNT_SERVICING)
AS

    -- Raises -20111 if the account already has an unauthorized request.
    PROCEDURE PR_CHECK_NO_PENDING (P_ACCOUNT IN STTM_CUST_ACCOUNT%ROWTYPE);

    -- Stores an unauthorized request and returns its reference.
    FUNCTION FN_CREATE (
        P_FUNCTION_ID    IN VARCHAR2,
        P_ACTION         IN VARCHAR2,
        P_ACCOUNT        IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_REASON         IN VARCHAR2,
        P_MAKER_ID       IN VARCHAR2,
        P_OFFSET_BRANCH  IN VARCHAR2 DEFAULT NULL,
        P_OFFSET_AC_NO   IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    -- Locks an unauthorized request for its checker, who must not be the maker (-20116, -20117).
    FUNCTION FN_LOCK (
        P_REQUEST_REF_NO  IN VARCHAR2,
        P_CHECKER_ID      IN VARCHAR2
    ) RETURN CSTM_ACCT_SERVICE_REQ%ROWTYPE;

    PROCEDURE PR_APPROVE (
        P_REQUEST_ID     IN NUMBER,
        P_CHECKER_ID     IN VARCHAR2,
        P_PAYOUT_REF_NO  IN VARCHAR2,   -- Only for a closure that paid out a balance
        P_PAYOUT_AMOUNT  IN NUMBER
    );

    PROCEDURE PR_REJECT (
        P_REQUEST_ID     IN NUMBER,
        P_CHECKER_ID     IN VARCHAR2,
        P_REMARKS        IN VARCHAR2
    );

END CSPKS_ACCT_REQUEST;
/
CREATE OR REPLACE PACKAGE BODY CSPKS_ACCT_REQUEST AS

    PROCEDURE PR_CHECK_NO_PENDING (P_ACCOUNT IN STTM_CUST_ACCOUNT%ROWTYPE) IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM CSTM_ACCT_SERVICE_REQ
         WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
           AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO
           AND AUTH_STAT = 'U';

        IF L_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20111, 'Account already has a request waiting for authorization.');
        END IF;
    END PR_CHECK_NO_PENDING;

    FUNCTION FN_CREATE (
        P_FUNCTION_ID    IN VARCHAR2,
        P_ACTION         IN VARCHAR2,
        P_ACCOUNT        IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_REASON         IN VARCHAR2,
        P_MAKER_ID       IN VARCHAR2,
        P_OFFSET_BRANCH  IN VARCHAR2 DEFAULT NULL,
        P_OFFSET_AC_NO   IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        L_ID      CSTM_ACCT_SERVICE_REQ.REQUEST_ID%TYPE := SEQ_ACCT_SERVICE_REQ.NEXTVAL;
        L_REF_NO  CSTM_ACCT_SERVICE_REQ.REQUEST_REF_NO%TYPE;
    BEGIN
        -- 16 characters, the longest reference the transfer tables accept.
        L_REF_NO := 'ASR' || TO_CHAR(SYSDATE, 'YYMMDD') || LPAD(TO_CHAR(L_ID), 7, '0');

        INSERT INTO CSTM_ACCT_SERVICE_REQ (
            REQUEST_ID, REQUEST_REF_NO, FUNCTION_ID, ACTION_CODE,
            BRANCH_CODE, CUST_AC_NO, CUST_NO, REASON,
            OFFSET_BRANCH, OFFSET_AC_NO, MAKER_ID
        ) VALUES (
            L_ID, L_REF_NO, P_FUNCTION_ID, P_ACTION,
            P_ACCOUNT.BRANCH_CODE, P_ACCOUNT.CUST_AC_NO, P_ACCOUNT.CUST_NO, TRIM(P_REASON),
            P_OFFSET_BRANCH, P_OFFSET_AC_NO, TRIM(P_MAKER_ID)
        );

        RETURN L_REF_NO;
    END FN_CREATE;

    FUNCTION FN_LOCK (
        P_REQUEST_REF_NO  IN VARCHAR2,
        P_CHECKER_ID      IN VARCHAR2
    ) RETURN CSTM_ACCT_SERVICE_REQ%ROWTYPE IS
        L_REQUEST CSTM_ACCT_SERVICE_REQ%ROWTYPE;
    BEGIN
        SELECT *
          INTO L_REQUEST
          FROM CSTM_ACCT_SERVICE_REQ
         WHERE REQUEST_REF_NO = TRIM(P_REQUEST_REF_NO)
           AND AUTH_STAT = 'U'
           FOR UPDATE;

        IF L_REQUEST.MAKER_ID = TRIM(P_CHECKER_ID) THEN
            RAISE_APPLICATION_ERROR(-20117, 'Maker cannot authorize or reject the request.');
        END IF;

        RETURN L_REQUEST;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20116, 'Request does not exist or is not waiting for authorization.');
    END FN_LOCK;

    PROCEDURE PR_APPROVE (
        P_REQUEST_ID     IN NUMBER,
        P_CHECKER_ID     IN VARCHAR2,
        P_PAYOUT_REF_NO  IN VARCHAR2,
        P_PAYOUT_AMOUNT  IN NUMBER
    ) IS
    BEGIN
        UPDATE CSTM_ACCT_SERVICE_REQ
           SET AUTH_STAT        = 'A',
               CHECKER_ID       = TRIM(P_CHECKER_ID),
               CHECKER_DT_STAMP = SYSDATE,
               PAYOUT_REF_NO    = P_PAYOUT_REF_NO,
               PAYOUT_AMOUNT    = P_PAYOUT_AMOUNT
         WHERE REQUEST_ID = P_REQUEST_ID;
    END PR_APPROVE;

    PROCEDURE PR_REJECT (
        P_REQUEST_ID     IN NUMBER,
        P_CHECKER_ID     IN VARCHAR2,
        P_REMARKS        IN VARCHAR2
    ) IS
    BEGIN
        UPDATE CSTM_ACCT_SERVICE_REQ
           SET AUTH_STAT        = 'R',
               CHECKER_ID       = TRIM(P_CHECKER_ID),
               CHECKER_DT_STAMP = SYSDATE,
               CHECKER_REMARKS  = TRIM(P_REMARKS)
         WHERE REQUEST_ID = P_REQUEST_ID;
    END PR_REJECT;

END CSPKS_ACCT_REQUEST;
/
