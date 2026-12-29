CREATE OR REPLACE PACKAGE PKG_CUSTOMER_SERVICING AS

    -- Update, deactivation and reactivation of an existing customer (CUS-004, CUS-008, CUS-009).
    --
    -- Maker-checker: a draft (never authorized) is updated at once. For an authorized customer
    -- the request is only stored; AUTHORIZE_REQUEST, by a different user, checks it again and
    -- applies it. AUTH_STAT is never set back to U, because that would stop the customer's transfers.
    --
    -- Deactivation closes the record (RECORD_STAT = C), which account opening and transfers check.
    -- Never commits: the caller owns the transaction.
    --
    -- Business errors:
    --   -20201 Invalid request                   -20208 Customer has open accounts
    --   -20202 Customer not found                -20209 Customer is already active
    --   -20203 Customer is inactive              -20210 User is not active in SMTB_USER
    --   -20204 Customer is not yet authorized    -20211 Customer is deceased
    --   -20205 Another request is waiting        -20212 Request not found or not waiting
    --   -20206 Customer changed meanwhile        -20213 Maker cannot be the checker
    --   -20207 Nothing to change

    -- P_CHANGES: JSON object of column name to text value; null clears the column.
    -- Dates are YYYY-MM-DD and decimals use a point.
    -- P_STATUS: APPLIED or PENDING_AUTHORIZATION (then P_REQUEST_REF_NO is set).
    PROCEDURE UPDATE_CUSTOMER (
        P_CUSTOMER_NO     IN  VARCHAR2,
        P_MOD_NO          IN  NUMBER,
        P_CHANGES         IN  CLOB,
        P_MAKER_ID        IN  VARCHAR2,
        P_STATUS          OUT VARCHAR2,
        P_REQUEST_REF_NO  OUT VARCHAR2,
        P_CURRENT_MOD_NO  OUT NUMBER
    );

    -- P_ACTION: DEACTIVATE or REACTIVATE
    PROCEDURE SUBMIT_STATUS_REQUEST (
        P_CUSTOMER_NO     IN  VARCHAR2,
        P_ACTION          IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_REQUEST_REF_NO  OUT VARCHAR2
    );

    PROCEDURE AUTHORIZE_REQUEST (
        P_REQUEST_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2
    );

    PROCEDURE REJECT_REQUEST (
        P_REQUEST_REF_NO  IN  VARCHAR2,
        P_CHECKER_ID      IN  VARCHAR2,
        P_REMARKS         IN  VARCHAR2
    );
END PKG_CUSTOMER_SERVICING;
/
CREATE OR REPLACE PACKAGE BODY PKG_CUSTOMER_SERVICING AS


    C_NLS CONSTANT VARCHAR2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';

    ------------------------------------------------------------
    -- Shared checks
    ------------------------------------------------------------
    PROCEDURE CHECK_USER (P_USER_ID IN VARCHAR2) IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM SMTB_USER
         WHERE USER_ID = TRIM(P_USER_ID)
           AND USER_STATUS = 'A'
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A'
           AND (START_DATE IS NULL OR START_DATE <= SYSDATE)
           AND (END_DATE IS NULL OR END_DATE >= TRUNC(SYSDATE));

        IF L_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20210, 'User is not an active user.');
        END IF;
    END CHECK_USER;

    PROCEDURE CHECK_TEXT (P_TEXT IN VARCHAR2, P_NAME IN VARCHAR2) IS
    BEGIN
        IF TRIM(P_TEXT) IS NULL OR LENGTH(TRIM(P_TEXT)) > 500 THEN
            RAISE_APPLICATION_ERROR(-20201, P_NAME || ' is required, with at most 500 characters.');
        END IF;
    END CHECK_TEXT;

    FUNCTION LOCK_CUSTOMER (P_CUSTOMER_NO IN VARCHAR2) RETURN STTM_CUSTOMER%ROWTYPE IS
        L_CUSTOMER STTM_CUSTOMER%ROWTYPE;
    BEGIN
        SELECT *
          INTO L_CUSTOMER
          FROM STTM_CUSTOMER
         WHERE CUSTOMER_NO = TRIM(P_CUSTOMER_NO)
           FOR UPDATE;
        RETURN L_CUSTOMER;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20202, 'Customer not found.');
    END LOCK_CUSTOMER;

    PROCEDURE CHECK_NO_PENDING_REQUEST (P_CUSTOMER_NO IN VARCHAR2) IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM CSTM_CUST_SERVICE_REQ
         WHERE CUSTOMER_NO = P_CUSTOMER_NO
           AND AUTH_STAT = 'U';

        IF L_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(-20205, 'Customer already has a request waiting for authorization.');
        END IF;
    END CHECK_NO_PENDING_REQUEST;

    PROCEDURE CHECK_UPDATE (P_CUSTOMER IN STTM_CUSTOMER%ROWTYPE, P_MOD_NO IN NUMBER) IS
    BEGIN
        IF P_CUSTOMER.RECORD_STAT = 'C' THEN
            RAISE_APPLICATION_ERROR(-20203, 'Customer is inactive.');
        END IF;
        IF P_MOD_NO IS NULL OR P_MOD_NO <> P_CUSTOMER.MOD_NO THEN
            RAISE_APPLICATION_ERROR(-20206, 'Customer was changed meanwhile. Read it again and retry.');
        END IF;
    END CHECK_UPDATE;

    PROCEDURE CHECK_STATUS_CHANGE (P_CUSTOMER IN STTM_CUSTOMER%ROWTYPE, P_ACTION IN VARCHAR2) IS
        L_COUNT NUMBER;
    BEGIN
        IF P_CUSTOMER.AUTH_STAT = 'U' THEN
            RAISE_APPLICATION_ERROR(-20204, 'Customer is not yet authorized.');
        END IF;

        IF P_ACTION = 'DEACTIVATE' THEN
            IF P_CUSTOMER.RECORD_STAT = 'C' THEN
                RAISE_APPLICATION_ERROR(-20203, 'Customer is already inactive.');
            END IF;

            SELECT COUNT(*)
              INTO L_COUNT
              FROM STTM_CUST_ACCOUNT
             WHERE CUST_NO = P_CUSTOMER.CUSTOMER_NO
               AND RECORD_STAT = 'O';

            IF L_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(-20208, 'Close the customer''s open accounts first.');
            END IF;
        ELSIF P_ACTION = 'REACTIVATE' THEN
            IF P_CUSTOMER.RECORD_STAT = 'O' THEN
                RAISE_APPLICATION_ERROR(-20209, 'Customer is already active.');
            END IF;
            IF P_CUSTOMER.DECEASED = 'Y' THEN
                RAISE_APPLICATION_ERROR(-20211, 'A deceased customer cannot be reactivated.');
            END IF;
        ELSE
            RAISE_APPLICATION_ERROR(-20201, 'Unsupported action.');
        END IF;
    END CHECK_STATUS_CHANGE;

    ------------------------------------------------------------
    -- Applying changes
    ------------------------------------------------------------
    PROCEDURE LOG_CHANGE (
        P_CUSTOMER_NO IN VARCHAR2, P_MOD_NO IN NUMBER, P_ACTION IN VARCHAR2, P_FIELD IN VARCHAR2,
        P_OLD IN VARCHAR2, P_NEW IN VARCHAR2, P_REF_NO IN VARCHAR2,
        P_MAKER_ID IN VARCHAR2, P_CHECKER_ID IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO CSTM_CUST_CHANGE_LOG (
            CUSTOMER_NO, MOD_NO, ACTION_CODE, FIELD_NAME, OLD_VALUE, NEW_VALUE,
            REQUEST_REF_NO, MAKER_ID, CHECKER_ID
        ) VALUES (
            P_CUSTOMER_NO, P_MOD_NO, P_ACTION, P_FIELD, P_OLD, P_NEW,
            P_REF_NO, P_MAKER_ID, P_CHECKER_ID
        );
    END LOG_CHANGE;

    -- The only columns that can be updated. Names from here are safe in dynamic SQL.
    FUNCTION TABLE_OF (P_FIELD IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
            WHEN P_FIELD IN ('CUSTOMER_CATEGORY', 'CUSTOMER_NAME1', 'CUSTOMER_NAME2', 'FULL_NAME',
                'SHORT_NAME', 'SHORT_NAME2', 'ADDRESS_LINE1', 'ADDRESS_LINE2', 'ADDRESS_LINE3',
                'ADDRESS_LINE4', 'COUNTRY', 'NATIONALITY', 'LANGUAGE', 'PINCODE', 'CUST_GROUP',
                'UNIQUE_ID_NAME', 'UNIQUE_ID_VALUE') THEN 'STTM_CUSTOMER'
            WHEN P_FIELD IN ('FIRST_NAME', 'MIDDLE_NAME', 'LAST_NAME', 'SEX', 'DATE_OF_BIRTH',
                'PLACE_OF_BIRTH', 'BIRTH_COUNTRY', 'PASSPORT_NO', 'PPT_ISS_DATE', 'PPT_EXP_DATE',
                'P_NATIONAL_ID', 'MARITAL_STATUS', 'E_MAIL', 'MOBILE_NUMBER', 'MOB_ISD_NO')
                THEN 'STTM_CUST_PERSONAL'
            WHEN P_FIELD IN ('EMPLOYER', 'EMPLOYMENT_STATUS', 'EMPLOYMENT_TENURE', 'DESIGNATION',
                'PREV_EMPLOYER', 'PREV_DESIGNATION', 'SALARY', 'SALARY_FREQ', 'CCY_PERS_INCEXP')
                THEN 'STTM_CUST_PROFESSIONAL'
            WHEN P_FIELD IN ('COMPANY_TYPE', 'BUSINESS_NATURE', 'GROUP_NAME', 'EMPLOYEE_NUMBER',
                'ANNUAL_TURNOVER', 'PARENT_CMPNY_COUNTRY', 'OTHR_COMPANY_TYPE', 'INCORPORATION_NO',
                'INCORPORATION_DATE', 'INCORPORATION_COUNTRY', 'REGISTERED_ADDRESS1',
                'REGISTERED_ADDRESS2', 'REGISTERED_ADDRESS3', 'REGISTERED_ADDRESS4')
                THEN 'STTM_CUST_CORPORATE'
        END;
    END TABLE_OF;

    PROCEDURE CHECK_FIELD (P_CUSTOMER_TYPE IN VARCHAR2, P_FIELD IN VARCHAR2, P_VALUE IN VARCHAR2) IS
        L_TABLE VARCHAR2(30) := TABLE_OF(P_FIELD);
    BEGIN
        IF L_TABLE IS NULL THEN
            RAISE_APPLICATION_ERROR(-20201, 'Field cannot be updated: ' || SUBSTR(P_FIELD, 1, 30));
        END IF;
        IF P_CUSTOMER_TYPE = 'I' AND L_TABLE = 'STTM_CUST_CORPORATE' THEN
            RAISE_APPLICATION_ERROR(
                -20201, 'Corporate information is not allowed for an individual customer.');
        END IF;
        IF P_CUSTOMER_TYPE = 'C' AND L_TABLE IN ('STTM_CUST_PERSONAL', 'STTM_CUST_PROFESSIONAL') THEN
            RAISE_APPLICATION_ERROR(
                -20201, 'Personal and professional information is not allowed for a corporate customer.');
        END IF;
        IF P_VALUE IS NULL AND P_FIELD IN ('CUSTOMER_CATEGORY', 'CUSTOMER_NAME1', 'SHORT_NAME') THEN
            RAISE_APPLICATION_ERROR(-20201, P_FIELD || ' cannot be empty.');
        END IF;
    END CHECK_FIELD;

    -- Sets one column and returns its old and new value as text.
    PROCEDURE SET_FIELD (
        P_CUSTOMER_NO IN VARCHAR2, P_FIELD IN VARCHAR2, P_VALUE IN VARCHAR2,
        P_OLD OUT VARCHAR2, P_NEW OUT VARCHAR2
    ) IS
        E_TOO_LONG      EXCEPTION; PRAGMA EXCEPTION_INIT(E_TOO_LONG, -12899);
        E_TOO_LARGE     EXCEPTION; PRAGMA EXCEPTION_INIT(E_TOO_LARGE, -1438);
        E_CHECK_FAILED  EXCEPTION; PRAGMA EXCEPTION_INIT(E_CHECK_FAILED, -2290);
        L_TABLE    VARCHAR2(30) := TABLE_OF(P_FIELD);
        L_AS_TEXT  VARCHAR2(200);
        L_DATE     DATE;
        L_NUMBER   NUMBER;

        FUNCTION CURRENT_VALUE RETURN VARCHAR2 IS
            L_TEXT VARCHAR2(4000);
        BEGIN
            EXECUTE IMMEDIATE 'SELECT ' || L_AS_TEXT || ' FROM ' || L_TABLE || ' WHERE CUSTOMER_NO = :1'
                INTO L_TEXT USING P_CUSTOMER_NO;
            RETURN L_TEXT;
        END CURRENT_VALUE;
    BEGIN
        IF P_FIELD IN ('DATE_OF_BIRTH', 'PPT_ISS_DATE', 'PPT_EXP_DATE', 'INCORPORATION_DATE') THEN
            L_AS_TEXT := 'TO_CHAR(' || P_FIELD || ', ''YYYY-MM-DD'')';
            P_OLD := CURRENT_VALUE;
            L_DATE := TO_DATE(P_VALUE, 'FXYYYY-MM-DD');
            EXECUTE IMMEDIATE 'UPDATE ' || L_TABLE || ' SET ' || P_FIELD || ' = :1 WHERE CUSTOMER_NO = :2'
                USING L_DATE, P_CUSTOMER_NO;
        ELSIF P_FIELD IN ('EMPLOYMENT_TENURE', 'SALARY', 'EMPLOYEE_NUMBER', 'ANNUAL_TURNOVER') THEN
            L_AS_TEXT := 'TO_CHAR(' || P_FIELD || ', ''TM9'', ''NLS_NUMERIC_CHARACTERS=''''.,'''''')';
            P_OLD := CURRENT_VALUE;
            L_NUMBER := TO_NUMBER(P_VALUE, TRANSLATE(LTRIM(P_VALUE, '-'), '0123456789.', '9999999999D'), C_NLS);
            EXECUTE IMMEDIATE 'UPDATE ' || L_TABLE || ' SET ' || P_FIELD || ' = :1 WHERE CUSTOMER_NO = :2'
                USING L_NUMBER, P_CUSTOMER_NO;
        ELSE
            L_AS_TEXT := P_FIELD;
            P_OLD := CURRENT_VALUE;
            EXECUTE IMMEDIATE 'UPDATE ' || L_TABLE || ' SET ' || P_FIELD || ' = :1 WHERE CUSTOMER_NO = :2'
                USING P_VALUE, P_CUSTOMER_NO;
        END IF;
        P_NEW := CURRENT_VALUE;
    EXCEPTION
        WHEN E_TOO_LONG OR E_TOO_LARGE OR E_CHECK_FAILED OR VALUE_ERROR OR INVALID_NUMBER THEN
            RAISE_APPLICATION_ERROR(-20201, 'Invalid value for ' || P_FIELD || '.');
    END SET_FIELD;

    -- Applies the changes, logs each changed field and returns the new MOD_NO.
    FUNCTION APPLY_CHANGES (
        P_CUSTOMER IN STTM_CUSTOMER%ROWTYPE, P_CHANGES IN CLOB, P_REF_NO IN VARCHAR2,
        P_MAKER_ID IN VARCHAR2, P_MAKER_DATE IN DATE, P_CHECKER_ID IN VARCHAR2
    ) RETURN NUMBER IS
        TYPE T_TABLES IS TABLE OF BOOLEAN INDEX BY VARCHAR2(30);
        L_CHANGES  JSON_OBJECT_T := JSON_OBJECT_T.PARSE(P_CHANGES);
        L_FIELDS   JSON_KEY_LIST := L_CHANGES.GET_KEYS;
        L_TOUCHED  T_TABLES;
        L_TABLE    VARCHAR2(30);
        L_VALUE    VARCHAR2(4000);
        L_OLD      VARCHAR2(4000);
        L_NEW      VARCHAR2(4000);
        L_MOD_NO   NUMBER := P_CUSTOMER.MOD_NO + 1;
        L_COUNT    NUMBER;
    BEGIN
        FOR I IN 1 .. L_CHANGES.GET_SIZE LOOP
            L_VALUE := TRIM(L_CHANGES.GET_STRING(L_FIELDS(I)));
            CHECK_FIELD(P_CUSTOMER.CUSTOMER_TYPE, L_FIELDS(I), L_VALUE);
            L_TABLE := TABLE_OF(L_FIELDS(I));

            -- Optional details may not have a row yet.
            EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || L_TABLE || ' WHERE CUSTOMER_NO = :1'
                INTO L_COUNT USING P_CUSTOMER.CUSTOMER_NO;
            IF L_COUNT = 0 AND L_VALUE IS NOT NULL THEN
                EXECUTE IMMEDIATE 'INSERT INTO ' || L_TABLE || ' (CUSTOMER_NO) VALUES (:1)'
                    USING P_CUSTOMER.CUSTOMER_NO;
                L_COUNT := 1;
            END IF;

            IF L_COUNT = 1 THEN
                SET_FIELD(P_CUSTOMER.CUSTOMER_NO, L_FIELDS(I), L_VALUE, L_OLD, L_NEW);
                IF L_OLD <> L_NEW OR (L_OLD IS NULL AND L_NEW IS NOT NULL)
                   OR (L_OLD IS NOT NULL AND L_NEW IS NULL) THEN
                    L_TOUCHED(L_TABLE) := TRUE;
                    LOG_CHANGE(P_CUSTOMER.CUSTOMER_NO, L_MOD_NO, 'UPDATE', L_FIELDS(I),
                               L_OLD, L_NEW, P_REF_NO, P_MAKER_ID, P_CHECKER_ID);
                END IF;
            END IF;
        END LOOP;

        IF L_TOUCHED.COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20207, 'The request does not change anything.');
        END IF;

        -- The customer record carries the version, so it is always stamped.
        L_TOUCHED('STTM_CUSTOMER') := TRUE;
        L_TABLE := L_TOUCHED.FIRST;
        WHILE L_TABLE IS NOT NULL LOOP
            EXECUTE IMMEDIATE
                'UPDATE ' || L_TABLE || ' SET MOD_NO = :1, MAKER_ID = :2, MAKER_DT_STAMP = :3,'
                || ' CHECKER_ID = :4, CHECKER_DT_STAMP = :5, AUTH_STAT = :6, ONCE_AUTH = :7'
                || ' WHERE CUSTOMER_NO = :8'
                USING L_MOD_NO, P_MAKER_ID, P_MAKER_DATE, P_CHECKER_ID,
                      CASE WHEN P_CHECKER_ID IS NOT NULL THEN SYSDATE END,
                      P_CUSTOMER.AUTH_STAT, P_CUSTOMER.ONCE_AUTH, P_CUSTOMER.CUSTOMER_NO;
            L_TABLE := L_TOUCHED.NEXT(L_TABLE);
        END LOOP;

        RETURN L_MOD_NO;
    END APPLY_CHANGES;

    ------------------------------------------------------------
    -- Maker
    ------------------------------------------------------------
    FUNCTION CREATE_REQUEST (
        P_CUSTOMER IN STTM_CUSTOMER%ROWTYPE, P_ACTION IN VARCHAR2, P_CHANGES IN CLOB,
        P_REASON IN VARCHAR2, P_MAKER_ID IN VARCHAR2
    ) RETURN VARCHAR2 IS
        L_ID      NUMBER := SEQ_CUST_SERVICE_REQ.NEXTVAL;
        L_REF_NO  CSTM_CUST_SERVICE_REQ.REQUEST_REF_NO%TYPE;
    BEGIN
        L_REF_NO := 'CSR' || TO_CHAR(SYSDATE, 'YYMMDD') || LPAD(TO_CHAR(L_ID), 7, '0');
        INSERT INTO CSTM_CUST_SERVICE_REQ (
            REQUEST_ID, REQUEST_REF_NO, ACTION_CODE, CUSTOMER_NO, BASE_MOD_NO, CHANGES, REASON, MAKER_ID
        ) VALUES (
            L_ID, L_REF_NO, P_ACTION, P_CUSTOMER.CUSTOMER_NO, P_CUSTOMER.MOD_NO, P_CHANGES,
            TRIM(P_REASON), TRIM(P_MAKER_ID)
        );
        RETURN L_REF_NO;
    END CREATE_REQUEST;

    PROCEDURE UPDATE_CUSTOMER (
        P_CUSTOMER_NO     IN  VARCHAR2,
        P_MOD_NO          IN  NUMBER,
        P_CHANGES         IN  CLOB,
        P_MAKER_ID        IN  VARCHAR2,
        P_STATUS          OUT VARCHAR2,
        P_REQUEST_REF_NO  OUT VARCHAR2,
        P_CURRENT_MOD_NO  OUT NUMBER
    ) IS
        L_CUSTOMER STTM_CUSTOMER%ROWTYPE;
        L_MOD_NO   NUMBER;
    BEGIN
        SAVEPOINT SP_UPDATE_CUSTOMER;

        CHECK_USER(P_MAKER_ID);
        L_CUSTOMER := LOCK_CUSTOMER(P_CUSTOMER_NO);
        CHECK_NO_PENDING_REQUEST(L_CUSTOMER.CUSTOMER_NO);
        CHECK_UPDATE(L_CUSTOMER, P_MOD_NO);
        L_MOD_NO := APPLY_CHANGES(L_CUSTOMER, P_CHANGES, NULL, TRIM(P_MAKER_ID), SYSDATE, NULL);

        IF L_CUSTOMER.AUTH_STAT = 'U' THEN
            P_STATUS := 'APPLIED';
            P_CURRENT_MOD_NO := L_MOD_NO;
        ELSE
            -- That was a trial run, so the maker sees invalid values now, not the checker later.
            ROLLBACK TO SP_UPDATE_CUSTOMER;
            L_CUSTOMER := LOCK_CUSTOMER(P_CUSTOMER_NO);
            CHECK_NO_PENDING_REQUEST(L_CUSTOMER.CUSTOMER_NO);
            CHECK_UPDATE(L_CUSTOMER, P_MOD_NO);
            P_REQUEST_REF_NO := CREATE_REQUEST(L_CUSTOMER, 'UPDATE', P_CHANGES, NULL, P_MAKER_ID);
            P_STATUS := 'PENDING_AUTHORIZATION';
            P_CURRENT_MOD_NO := L_CUSTOMER.MOD_NO;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_UPDATE_CUSTOMER;
            RAISE;
    END UPDATE_CUSTOMER;

    PROCEDURE SUBMIT_STATUS_REQUEST (
        P_CUSTOMER_NO     IN  VARCHAR2,
        P_ACTION          IN  VARCHAR2,
        P_REASON          IN  VARCHAR2,
        P_MAKER_ID        IN  VARCHAR2,
        P_REQUEST_REF_NO  OUT VARCHAR2
    ) IS
        L_CUSTOMER STTM_CUSTOMER%ROWTYPE;
    BEGIN
        SAVEPOINT SP_STATUS_REQUEST;

        CHECK_TEXT(P_REASON, 'Reason');
        CHECK_USER(P_MAKER_ID);
        L_CUSTOMER := LOCK_CUSTOMER(P_CUSTOMER_NO);
        CHECK_NO_PENDING_REQUEST(L_CUSTOMER.CUSTOMER_NO);
        CHECK_STATUS_CHANGE(L_CUSTOMER, P_ACTION);
        P_REQUEST_REF_NO := CREATE_REQUEST(L_CUSTOMER, P_ACTION, NULL, P_REASON, P_MAKER_ID);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_STATUS_REQUEST;
            RAISE;
    END SUBMIT_STATUS_REQUEST;

    ------------------------------------------------------------
    -- Checker
    ------------------------------------------------------------
    FUNCTION LOCK_REQUEST (P_REQUEST_REF_NO IN VARCHAR2, P_CHECKER_ID IN VARCHAR2)
        RETURN CSTM_CUST_SERVICE_REQ%ROWTYPE IS
        L_REQUEST CSTM_CUST_SERVICE_REQ%ROWTYPE;
    BEGIN
        CHECK_USER(P_CHECKER_ID);
        SELECT *
          INTO L_REQUEST
          FROM CSTM_CUST_SERVICE_REQ
         WHERE REQUEST_REF_NO = TRIM(P_REQUEST_REF_NO)
           AND AUTH_STAT = 'U'
           FOR UPDATE;
        IF L_REQUEST.MAKER_ID = TRIM(P_CHECKER_ID) THEN
            RAISE_APPLICATION_ERROR(-20213, 'Maker cannot authorize or reject the request.');
        END IF;
        RETURN L_REQUEST;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20212, 'Request does not exist or is not waiting for authorization.');
    END LOCK_REQUEST;

    PROCEDURE AUTHORIZE_REQUEST (P_REQUEST_REF_NO IN VARCHAR2, P_CHECKER_ID IN VARCHAR2) IS
        L_CHECKER   CSTM_CUST_SERVICE_REQ.CHECKER_ID%TYPE;
        L_REQUEST   CSTM_CUST_SERVICE_REQ%ROWTYPE;
        L_CUSTOMER  STTM_CUSTOMER%ROWTYPE;
        L_STATUS    STTM_CUSTOMER.RECORD_STAT%TYPE;
        L_MOD_NO    NUMBER;
    BEGIN
        SAVEPOINT SP_AUTHORIZE;

        L_REQUEST := LOCK_REQUEST(P_REQUEST_REF_NO, P_CHECKER_ID);
        L_CHECKER := TRIM(P_CHECKER_ID);
        L_CUSTOMER := LOCK_CUSTOMER(L_REQUEST.CUSTOMER_NO);

        -- The customer may have changed since the request, so every rule is checked again.
        IF L_REQUEST.ACTION_CODE = 'UPDATE' THEN
            CHECK_UPDATE(L_CUSTOMER, L_REQUEST.BASE_MOD_NO);
            L_MOD_NO := APPLY_CHANGES(L_CUSTOMER, L_REQUEST.CHANGES, L_REQUEST.REQUEST_REF_NO,
                                      L_REQUEST.MAKER_ID, L_REQUEST.MAKER_DT_STAMP, L_CHECKER);
        ELSE
            CHECK_STATUS_CHANGE(L_CUSTOMER, L_REQUEST.ACTION_CODE);
            L_STATUS := CASE L_REQUEST.ACTION_CODE WHEN 'DEACTIVATE' THEN 'C' ELSE 'O' END;
            L_MOD_NO := L_CUSTOMER.MOD_NO + 1;

            UPDATE STTM_CUSTOMER
               SET RECORD_STAT      = L_STATUS,
                   MOD_NO           = L_MOD_NO,
                   MAKER_ID         = L_REQUEST.MAKER_ID,
                   MAKER_DT_STAMP   = L_REQUEST.MAKER_DT_STAMP,
                   CHECKER_ID       = L_CHECKER,
                   CHECKER_DT_STAMP = SYSDATE
             WHERE CUSTOMER_NO = L_CUSTOMER.CUSTOMER_NO;

            LOG_CHANGE(L_CUSTOMER.CUSTOMER_NO, L_MOD_NO, L_REQUEST.ACTION_CODE, 'RECORD_STAT',
                       L_CUSTOMER.RECORD_STAT, L_STATUS, L_REQUEST.REQUEST_REF_NO,
                       L_REQUEST.MAKER_ID, L_CHECKER);
        END IF;

        UPDATE CSTM_CUST_SERVICE_REQ
           SET AUTH_STAT = 'A', CHECKER_ID = L_CHECKER, CHECKER_DT_STAMP = SYSDATE
         WHERE REQUEST_ID = L_REQUEST.REQUEST_ID;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_AUTHORIZE;
            RAISE;
    END AUTHORIZE_REQUEST;

    PROCEDURE REJECT_REQUEST (
        P_REQUEST_REF_NO IN VARCHAR2, P_CHECKER_ID IN VARCHAR2, P_REMARKS IN VARCHAR2
    ) IS
        L_REQUEST CSTM_CUST_SERVICE_REQ%ROWTYPE;
    BEGIN
        SAVEPOINT SP_REJECT;
        CHECK_TEXT(P_REMARKS, 'Remarks');
        L_REQUEST := LOCK_REQUEST(P_REQUEST_REF_NO, P_CHECKER_ID);
        UPDATE CSTM_CUST_SERVICE_REQ
           SET AUTH_STAT = 'R', CHECKER_ID = TRIM(P_CHECKER_ID), CHECKER_DT_STAMP = SYSDATE,
               CHECKER_REMARKS = TRIM(P_REMARKS)
         WHERE REQUEST_ID = L_REQUEST.REQUEST_ID;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_REJECT;
            RAISE;
    END REJECT_REQUEST;

END PKG_CUSTOMER_SERVICING;
/
