-- STDACLOS, account closure: when an account may close, and the payout of its balance.
-- The payout is a fund transfer, so FTPKS_FTDTRONL_MAIN must be installed first.
CREATE OR REPLACE PACKAGE STPKS_STDACLOS AUTHID DEFINER
    ACCESSIBLE BY (PACKAGE PKG_ACCOUNT_SERVICING)
AS

    -- Also the source code of the payout, as FTPKS_FTDTRONL_UTILS.C_SOURCE_CLOSURE expects.
    C_FUNCTION_ID CONSTANT VARCHAR2(8) := 'STDACLOS';

    -- Raises -20108 to -20110, -20114 or -20115 if the account cannot close now.
    PROCEDURE PR_VALIDATE (
        P_ACCOUNT        IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_OFFSET_BRANCH  IN VARCHAR2,
        P_OFFSET_AC_NO   IN VARCHAR2
    );

    -- Checks the rules again, because the account may have changed, pays out and closes.
    -- The payout values stay null if the balance was zero.
    PROCEDURE PR_APPLY (
        P_REQUEST        IN  CSTM_ACCT_SERVICE_REQ%ROWTYPE,
        P_ACCOUNT        IN  STTM_CUST_ACCOUNT%ROWTYPE,
        P_CHECKER        IN  VARCHAR2,
        P_PAYOUT_REF_NO  OUT VARCHAR2,
        P_PAYOUT_AMOUNT  OUT NUMBER
    );

END STPKS_STDACLOS;
/
CREATE OR REPLACE PACKAGE BODY STPKS_STDACLOS AS

    -- Internal transfer product without charges. It works in its default currency only.
    C_PAYOUT_PRODUCT CONSTANT VARCHAR2(4) := 'OWNR';

    PROCEDURE PR_VALIDATE (
        P_ACCOUNT        IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_OFFSET_BRANCH  IN VARCHAR2,
        P_OFFSET_AC_NO   IN VARCHAR2
    ) IS
        L_COUNT NUMBER;
    BEGIN
        IF P_ACCOUNT.AC_STAT_FROZEN = 'Y' OR P_ACCOUNT.AC_STAT_BLOCK = 'Y' THEN
            RAISE_APPLICATION_ERROR(-20108, 'Account is frozen or blocked.');
        END IF;

        IF P_ACCOUNT.ACY_CURR_BALANCE < 0 THEN
            RAISE_APPLICATION_ERROR(-20109, 'Account is overdrawn.');
        END IF;

        SELECT (SELECT COUNT(*)
                  FROM CATM_AMOUNT_BLOCKS
                 WHERE BRANCH = P_ACCOUNT.BRANCH_CODE
                   AND ACCOUNT = P_ACCOUNT.CUST_AC_NO
                   AND RECORD_STAT = 'O'
                   AND (EXPIRY_DATE IS NULL OR EXPIRY_DATE >= TRUNC(SYSDATE)))
             + (SELECT COUNT(*)
                  FROM FTTB_CONTRACT_MASTER
                 WHERE PROCESS_STATUS IN ('CAPTURED', 'AUTHORIZED', 'PENDING_RELEASE', 'FUNDING_EXCEPTION')
                   AND (   (DR_ACC_BRN = P_ACCOUNT.BRANCH_CODE AND DR_ACCOUNT = P_ACCOUNT.CUST_AC_NO)
                        OR (CR_ACC_BRN = P_ACCOUNT.BRANCH_CODE AND CR_ACCOUNT = P_ACCOUNT.CUST_AC_NO)))
          INTO L_COUNT
          FROM DUAL;

        IF L_COUNT > 0
           OR P_ACCOUNT.ACY_BLOCKED_AMOUNT <> 0
           OR P_ACCOUNT.ACY_UNCOLLECTED <> 0
           OR P_ACCOUNT.ACY_UNAUTH_DR <> 0
           OR P_ACCOUNT.ACY_UNAUTH_CR <> 0
        THEN
            RAISE_APPLICATION_ERROR(
                -20110, 'Account has blocked or uncleared amounts, or unprocessed transfers.');
        END IF;

        -- Interest accrued after the last liquidation
        SELECT COUNT(*)
          INTO L_COUNT
          FROM ICTB_ACC_PR
         WHERE BRN = P_ACCOUNT.BRANCH_CODE
           AND ACC = P_ACCOUNT.CUST_AC_NO
           AND RECORD_STAT = 'O'
           AND LAST_ACCR_DT > NVL(LAST_LIQ_DT, LAST_ACCR_DT - 1);

        IF L_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(-20115, 'Liquidate the accrued interest before closure.');
        END IF;

        IF P_OFFSET_AC_NO IS NULL THEN
            IF P_ACCOUNT.ACY_CURR_BALANCE > 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20114, 'An offset account is required to pay out the balance.');
            END IF;
            RETURN;
        END IF;

        SELECT COUNT(*)
          INTO L_COUNT
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = P_OFFSET_BRANCH
           AND CUST_AC_NO = P_OFFSET_AC_NO
           AND CUST_NO = P_ACCOUNT.CUST_NO
           AND CCY = P_ACCOUNT.CCY
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A'
           AND NOT (BRANCH_CODE = P_ACCOUNT.BRANCH_CODE AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO);

        IF L_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20114,
                'Offset account must be another open account of the customer in the same currency.');
        END IF;
    END PR_VALIDATE;

    -- Pays the whole balance to the offset account and returns the FT reference.
    FUNCTION PAY_OUT (
        P_REQUEST  IN CSTM_ACCT_SERVICE_REQ%ROWTYPE,
        P_ACCOUNT  IN STTM_CUST_ACCOUNT%ROWTYPE,
        P_CHECKER  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        L_FT         FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        L_ERR_CODE   VARCHAR2(4000);
        L_ERR_PARAMS VARCHAR2(4000);
        L_BALANCE    NUMBER;
    BEGIN
        L_FT.PRODUCT_CODE := C_PAYOUT_PRODUCT;
        L_FT.SOURCE_CODE  := C_FUNCTION_ID;
        L_FT.SOURCE_REF   := P_REQUEST.REQUEST_REF_NO;
        L_FT.BRANCH_CODE  := P_ACCOUNT.BRANCH_CODE;
        L_FT.DR_ACC_BRN   := P_ACCOUNT.BRANCH_CODE;
        L_FT.DR_ACCOUNT   := P_ACCOUNT.CUST_AC_NO;
        L_FT.CR_ACC_BRN   := P_REQUEST.OFFSET_BRANCH;
        L_FT.CR_ACCOUNT   := P_REQUEST.OFFSET_AC_NO;
        L_FT.DR_CCY       := P_ACCOUNT.CCY;
        L_FT.DR_AMOUNT    := P_ACCOUNT.ACY_CURR_BALANCE;
        L_FT.NARRATIVE    := 'Account closure ' || P_REQUEST.REQUEST_REF_NO;
        L_FT.MAKER_ID     := P_REQUEST.MAKER_ID;

        BEGIN
            IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                       FTPKS_FTDTRONL_MAIN.C_NEW, L_FT, L_ERR_CODE, L_ERR_PARAMS) THEN
                RAISE_APPLICATION_ERROR(-20113, L_ERR_CODE || ': ' || L_ERR_PARAMS);
            END IF;
            L_FT.CHECKER_ID := P_CHECKER;
            IF NOT FTPKS_FTDTRONL_MAIN.FN_MAIN(
                       FTPKS_FTDTRONL_MAIN.C_AUTH, L_FT, L_ERR_CODE, L_ERR_PARAMS) THEN
                RAISE_APPLICATION_ERROR(-20113, L_ERR_CODE || ': ' || L_ERR_PARAMS);
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                RAISE_APPLICATION_ERROR(
                    -20113,
                    'Payout failed: ' || SUBSTR(REGEXP_REPLACE(SQLERRM, 'ORA-[0-9]{5}: '), 1, 400));
        END;

        SELECT ACY_CURR_BALANCE
          INTO L_BALANCE
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = P_ACCOUNT.BRANCH_CODE
           AND CUST_AC_NO = P_ACCOUNT.CUST_AC_NO;

        IF L_BALANCE <> 0 THEN
            RAISE_APPLICATION_ERROR(-20113, 'Payout failed: balance is not zero afterwards.');
        END IF;

        RETURN L_FT.CONTRACT_REF_NO;
    END PAY_OUT;

    PROCEDURE PR_APPLY (
        P_REQUEST        IN  CSTM_ACCT_SERVICE_REQ%ROWTYPE,
        P_ACCOUNT        IN  STTM_CUST_ACCOUNT%ROWTYPE,
        P_CHECKER        IN  VARCHAR2,
        P_PAYOUT_REF_NO  OUT VARCHAR2,
        P_PAYOUT_AMOUNT  OUT NUMBER
    ) IS
    BEGIN
        PR_VALIDATE(P_ACCOUNT, P_REQUEST.OFFSET_BRANCH, P_REQUEST.OFFSET_AC_NO);
        IF P_ACCOUNT.ACY_CURR_BALANCE > 0 THEN
            P_PAYOUT_REF_NO := PAY_OUT(P_REQUEST, P_ACCOUNT, P_CHECKER);
            P_PAYOUT_AMOUNT := P_ACCOUNT.ACY_CURR_BALANCE;
        END IF;
        STPKS_ACCOUNT.PR_CHANGE_FIELD(
            P_REQUEST, P_ACCOUNT, 'RECORD_STAT', 'O', 'C', 'CLOSE', P_CHECKER);
    END PR_APPLY;

END STPKS_STDACLOS;
/
