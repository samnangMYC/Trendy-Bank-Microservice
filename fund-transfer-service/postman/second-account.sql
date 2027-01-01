-- Adds the account that receives the money in fund-transfer-service.postman_collection.json: KHR, balance 0.
-- The development database has only one usable KHR account, and the API cannot approve a new one.
-- Run once: bash tools/db/sql.sh --strict fund-transfer-service/postman/second-account.sql
DECLARE
    L_COUNT NUMBER;
BEGIN
    SELECT COUNT(*) INTO L_COUNT FROM STTM_CUST_ACCOUNT
     WHERE BRANCH_CODE = '001' AND CUST_AC_NO = '000000000000010005';
    IF L_COUNT > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Account 000000000000010005 exists already. Nothing was changed.');
        RETURN;
    END IF;
    INSERT INTO STTM_CUST_ACCOUNT(
        BRANCH_CODE, CUST_AC_NO, AC_DESC, CUST_NO, CCY, ACCOUNT_CLASS, DR_GL, CR_GL,
        AC_OPEN_DATE, RECORD_STAT, AUTH_STAT, ONCE_AUTH, MAKER_ID, CHECKER_ID, CHECKER_DT_STAMP
    )
    SELECT BRANCH_CODE, '000000000000010005', 'POSTMAN TEST RECEIVER', CUST_NO, CCY, ACCOUNT_CLASS, DR_GL, CR_GL,
           SYSDATE, 'O', 'A', 'Y', 'LABMAKER', 'LABCHECKER', SYSDATE
      FROM STTM_CUST_ACCOUNT
     WHERE BRANCH_CODE = '001' AND CUST_AC_NO = '000000000000010004';
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Account 000000000000010005 was added.');
END;
/
