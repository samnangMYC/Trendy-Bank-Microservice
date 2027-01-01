CREATE OR REPLACE PACKAGE PKG_ACCOUNT_SERVICING AS


    ------------------------------------------------------------
    -- ACC-006: request a status change
    -- P_ACTION: BLOCK, UNBLOCK, FREEZE, UNFREEZE, NO_DEBIT, ALLOW_DEBIT,
    --           NO_CREDIT, ALLOW_CREDIT, REACTIVATE (dormant account)
    ------------------------------------------------------------
    PROCEDURE SUBMIT_STATUS_CHANGE (
        P_BRANCH_CODE     IN  VARCHAR2,
        P_CUST_AC_NO      IN  VARCHAR2,
        P_ACTION          IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_REQUEST_REF_NO  OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- ACC-007: request closure
    -- The offset account receives the remaining balance. It is required unless the
    -- balance is zero, and must belong to the same customer in the same currency.
    ------------------------------------------------------------
    PROCEDURE SUBMIT_CLOSURE (
        P_BRANCH_CODE     IN  VARCHAR2,
        P_CUST_AC_NO      IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_OFFSET_BRANCH   IN  VARCHAR2 DEFAULT NULL,
        P_OFFSET_AC_NO    IN  VARCHAR2 DEFAULT NULL,
        P_REQUEST_REF_NO  OUT VARCHAR2
    );

    ------------------------------------------------------------
    -- Checker: apply or reject an unauthorized request
    ------------------------------------------------------------
    PROCEDURE AUTHORIZE_REQUEST (
        P_REQUEST_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_ACCOUNT_STATUS  OUT VARCHAR2
    );

    PROCEDURE REJECT_REQUEST (
        P_REQUEST_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2
    );

END PKG_ACCOUNT_SERVICING;
/
