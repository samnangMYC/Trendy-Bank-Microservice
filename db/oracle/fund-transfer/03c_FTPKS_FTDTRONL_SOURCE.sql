-- Where a transfer comes from: a branch, where staff enter it, or a channel such as mobile banking,
-- where the customer does. The idea is FLEXCUBE's upload source and its preferences; the names are ours.
CREATE OR REPLACE PACKAGE FTPKS_FTDTRONL_SOURCE AUTHID DEFINER AS

    C_BRANCH  CONSTANT VARCHAR2(1) := 'B';
    C_CHANNEL CONSTANT VARCHAR2(1) := 'C';

    -- TRUE if the source exists with this type and is open and authorized.
    FUNCTION FN_IS_OPEN(P_SOURCE_CODE IN VARCHAR2, P_SOURCE_TYPE IN VARCHAR2) RETURN BOOLEAN;

    -- May this source use the product and currency, and is the amount within its own limits? They
    -- apply together with the limits of the product. The caller has locked the debit account.
    FUNCTION FN_CHECK_LIMITS(
        P_FTDTRONL   IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE   IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN;

    -- TRUE if a transfer of this amount is posted at once, without a checker. Never for a branch, and
    -- not if there is a warning: then a person has to look at it.
    FUNCTION FN_AUTO_AUTHORIZES(P_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL) RETURN BOOLEAN;

END FTPKS_FTDTRONL_SOURCE;
/
CREATE OR REPLACE PACKAGE BODY FTPKS_FTDTRONL_SOURCE AS

    FUNCTION FN_IS_OPEN(P_SOURCE_CODE IN VARCHAR2, P_SOURCE_TYPE IN VARCHAR2) RETURN BOOLEAN IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM FTTM_SOURCE
         WHERE SOURCE_CODE = P_SOURCE_CODE
           AND SOURCE_TYPE = P_SOURCE_TYPE
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A';
        RETURN L_COUNT = 1;
    END FN_IS_OPEN;

    -- FALSE if there is no open and authorized row.
    FUNCTION FN_GET_PREF(
        P_FTDTRONL IN  FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_PREF     OUT FTTM_SOURCE_PREF%ROWTYPE
    ) RETURN BOOLEAN IS
    BEGIN
        SELECT P.*
          INTO P_PREF
          FROM FTTM_SOURCE_PREF P
         WHERE P.SOURCE_CODE = P_FTDTRONL.SOURCE_CODE
           AND P.PRODUCT_CODE = P_FTDTRONL.PRODUCT_CODE
           AND P.CURRENCY_CODE = P_FTDTRONL.DR_CCY
           AND P.RECORD_STAT = 'O'
           AND P.AUTH_STAT = 'A';
        RETURN TRUE;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN FALSE;
    END FN_GET_PREF;

    FUNCTION FN_CHECK_LIMITS(
        P_FTDTRONL   IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL,
        P_ERR_CODE   IN OUT VARCHAR2,
        P_ERR_PARAMS IN OUT VARCHAR2
    ) RETURN BOOLEAN IS
        L_PREF  FTTM_SOURCE_PREF%ROWTYPE;
        L_TOTAL NUMBER;
    BEGIN
        IF NOT FN_GET_PREF(P_FTDTRONL, L_PREF) THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-034', 'This kind of transfer is not available in this channel.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        IF P_FTDTRONL.DR_AMOUNT > L_PREF.MAX_AMOUNT THEN
            RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                'FT-015', 'Transfer amount exceeds the maximum of the channel.', P_ERR_CODE, P_ERR_PARAMS);
        END IF;
        IF L_PREF.DAILY_LIMIT IS NOT NULL THEN
            SELECT NVL(SUM(DR_AMOUNT), 0)
              INTO L_TOTAL
              FROM FTTB_CONTRACT_MASTER
             WHERE SOURCE_CODE = P_FTDTRONL.SOURCE_CODE
               AND DR_ACC_BRN = P_FTDTRONL.DR_ACC_BRN
               AND DR_ACCOUNT = P_FTDTRONL.DR_ACCOUNT
               AND BOOK_DATE >= TRUNC(P_FTDTRONL.BOOK_DATE)
               AND BOOK_DATE < TRUNC(P_FTDTRONL.BOOK_DATE) + 1
               AND CONTRACT_REF_NO <> P_FTDTRONL.CONTRACT_REF_NO
               AND PROCESS_STATUS IN ('CAPTURED', 'AUTHORIZED', 'PENDING_RELEASE', 'FUNDING_EXCEPTION', 'PROCESSED');
            IF L_TOTAL + P_FTDTRONL.DR_AMOUNT > L_PREF.DAILY_LIMIT THEN
                RETURN FTPKS_FTDTRONL_UTILS.FN_FAIL(
                    'FT-016', 'Daily transfer limit of the channel exceeded.', P_ERR_CODE, P_ERR_PARAMS);
            END IF;
        END IF;
        RETURN TRUE;
    END FN_CHECK_LIMITS;

    FUNCTION FN_AUTO_AUTHORIZES(P_FTDTRONL IN FTPKS_FTDTRONL_MAIN.TY_FTDTRONL) RETURN BOOLEAN IS
        L_PREF FTTM_SOURCE_PREF%ROWTYPE;
    BEGIN
        RETURN FN_IS_OPEN(P_FTDTRONL.SOURCE_CODE, C_CHANNEL)
           AND NVL(CARDINALITY(P_FTDTRONL.OVERRIDES), 0) = 0
           AND FN_GET_PREF(P_FTDTRONL, L_PREF)
           AND P_FTDTRONL.DR_AMOUNT <= L_PREF.AUTO_AUTH_LIMIT;
    END FN_AUTO_AUTHORIZES;

END FTPKS_FTDTRONL_SOURCE;
/
