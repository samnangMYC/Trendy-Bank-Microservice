CREATE OR REPLACE PACKAGE PKG_ACCOUNT_MAINTENANCE AS


    ------------------------------------------------------------
    -- CREATE ACCOUNT CLASS
    ------------------------------------------------------------
    PROCEDURE CREATE_ACCOUNT_CLASS (
        P_ACCOUNT_CLASS  IN STTM_ACCOUNT_CLASS.ACCOUNT_CLASS%TYPE,
        P_DESCRIPTION    IN STTM_ACCOUNT_CLASS.DESCRIPTION%TYPE,
        P_AC_CLASS_TYPE  IN STTM_ACCOUNT_CLASS.AC_CLASS_TYPE%TYPE,
        P_DORMANCY       IN STTM_ACCOUNT_CLASS.DORMANCY%TYPE,
        P_ACC_STMT_TYPE  IN STTM_ACCOUNT_CLASS.ACC_STMT_TYPE%TYPE,
        P_ACC_STMT_CYCLE IN STTM_ACCOUNT_CLASS.ACC_STMT_CYCLE%TYPE,
        P_STATEMENT_DAY  IN STTM_ACCOUNT_CLASS.STATEMENT_DAY%TYPE,
        P_DR_GL_LINE     IN STTM_ACCOUNT_CLASS.DR_GL_LINE%TYPE,
        P_CR_GL_LINE     IN STTM_ACCOUNT_CLASS.CR_GL_LINE%TYPE
    );

    ------------------------------------------------------------
    -- CREATE CUSTOMER ACCOUNT
    ------------------------------------------------------------
    PROCEDURE CREATE_ACCOUNT (
        P_BRANCH_CODE          IN STTM_CUST_ACCOUNT.BRANCH_CODE%TYPE,
        P_CUST_AC_NO           IN STTM_CUST_ACCOUNT.CUST_AC_NO%TYPE,
        P_CUST_NO              IN STTM_CUST_ACCOUNT.CUST_NO%TYPE,
        P_CCY                  IN STTM_CUST_ACCOUNT.CCY%TYPE,
        P_ACCOUNT_CLASS        IN STTM_CUST_ACCOUNT.ACCOUNT_CLASS%TYPE,
        P_AC_DESC              IN STTM_CUST_ACCOUNT.AC_DESC%TYPE,

        -- Account settings
        P_JOINT_AC_INDICATOR   IN STTM_CUST_ACCOUNT.JOINT_AC_INDICATOR%TYPE DEFAULT 'S',
        P_AC_OPEN_DATE         IN STTM_CUST_ACCOUNT.AC_OPEN_DATE%TYPE DEFAULT NULL,
        P_AC_STMT_DAY          IN STTM_CUST_ACCOUNT.AC_STMT_DAY%TYPE DEFAULT 1,
        P_AC_STMT_CYCLE        IN STTM_CUST_ACCOUNT.AC_STMT_CYCLE%TYPE DEFAULT 'M',
        P_AC_STMT_TYPE         IN STTM_CUST_ACCOUNT.AC_STMT_TYPE%TYPE DEFAULT 'S',

        -- Facilities
        P_CHEQUE_BOOK_FACILITY IN STTM_CUST_ACCOUNT.CHEQUE_BOOK_FACILITY%TYPE DEFAULT 'N',
        P_ATM_FACILITY         IN STTM_CUST_ACCOUNT.ATM_FACILITY%TYPE DEFAULT 'Y',
        P_PASSBOOK_FACILITY    IN STTM_CUST_ACCOUNT.PASSBOOK_FACILITY%TYPE DEFAULT 'N',

        -- Limits
        P_OFFLINE_LIMIT        IN STTM_CUST_ACCOUNT.OFFLINE_LIMIT%TYPE DEFAULT 0,
        P_MIN_REQD_BAL         IN STTM_CUST_ACCOUNT.MIN_REQD_BAL%TYPE DEFAULT 0,

        -- Account configuration
        P_ACCOUNT_TYPE         IN STTM_CUST_ACCOUNT.ACCOUNT_TYPE%TYPE DEFAULT 'S',
        P_MEDIA                IN STTM_CUST_ACCOUNT.MEDIA%TYPE DEFAULT 'MOBILE',

        -- Maker
        P_MAKER_ID             IN STTM_CUST_ACCOUNT.MAKER_ID%TYPE DEFAULT NULL
    );

END PKG_ACCOUNT_MAINTENANCE;
/
CREATE OR REPLACE PACKAGE BODY PKG_ACCOUNT_MAINTENANCE AS


    ------------------------------------------------------------
    -- CREATE ACCOUNT CLASS
    ------------------------------------------------------------
    PROCEDURE CREATE_ACCOUNT_CLASS (
        P_ACCOUNT_CLASS  IN STTM_ACCOUNT_CLASS.ACCOUNT_CLASS%TYPE,
        P_DESCRIPTION    IN STTM_ACCOUNT_CLASS.DESCRIPTION%TYPE,
        P_AC_CLASS_TYPE  IN STTM_ACCOUNT_CLASS.AC_CLASS_TYPE%TYPE,
        P_DORMANCY       IN STTM_ACCOUNT_CLASS.DORMANCY%TYPE,
        P_ACC_STMT_TYPE  IN STTM_ACCOUNT_CLASS.ACC_STMT_TYPE%TYPE,
        P_ACC_STMT_CYCLE IN STTM_ACCOUNT_CLASS.ACC_STMT_CYCLE%TYPE,
        P_STATEMENT_DAY  IN STTM_ACCOUNT_CLASS.STATEMENT_DAY%TYPE,
        P_DR_GL_LINE     IN STTM_ACCOUNT_CLASS.DR_GL_LINE%TYPE,
        P_CR_GL_LINE     IN STTM_ACCOUNT_CLASS.CR_GL_LINE%TYPE
    ) IS
    BEGIN

        SAVEPOINT SP_CREATE_ACCOUNT_CLASS;

        --------------------------------------------------------
        -- 1. Validate mandatory fields
        --------------------------------------------------------
        IF P_ACCOUNT_CLASS IS NULL
           OR P_DESCRIPTION IS NULL
           OR P_AC_CLASS_TYPE IS NULL
        THEN
            RAISE_APPLICATION_ERROR(
                -20010,
                'Required account class information is missing.'
            );
        END IF;

        --------------------------------------------------------
        -- 2. Insert account class
        --------------------------------------------------------
        INSERT INTO STTM_ACCOUNT_CLASS (
            ACCOUNT_CLASS,
            DESCRIPTION,
            AC_CLASS_TYPE,
            DORMANCY,
            ACC_STMT_TYPE,
            ACC_STMT_CYCLE,
            STATEMENT_DAY,
            LIMIT_CHECK_REQUIRE,
            OVERDRAFT_FACILITY,
            IC_INCLUSION,
            TRACK_ACCRUED_IC,
            PASSBOOK_FACILITY,
            CHEQUE_BOOK_FACILITY,
            ATM_FACILITY,
            DR_GL_LINE,
            CR_GL_LINE,
            NATURAL_GL_SIGN,
            BRANCH_LIST,
            CCY_LIST,
            CUSCAT_LIST,
            MOD_NO,
            RECORD_STAT,
            ONCE_AUTH,
            AUTH_STAT,
            MAKER_ID,
            MAKER_DT_STAMP,
            CHECKER_ID,
            CHECKER_DT_STAMP
        )
        VALUES (
            P_ACCOUNT_CLASS,
            P_DESCRIPTION,
            P_AC_CLASS_TYPE,
            P_DORMANCY,
            P_ACC_STMT_TYPE,
            P_ACC_STMT_CYCLE,
            P_STATEMENT_DAY,
            'Y',
            'N',
            'Y',
            'Y',
            'N',
            'N',
            'Y',
            P_DR_GL_LINE,
            P_CR_GL_LINE,
            'C',
            'Y',
            'Y',
            'N',
            1,
            'O',
            'N',
            'U',
            USER,
            SYSDATE,
            NULL,
            NULL
        );

        DBMS_OUTPUT.PUT_LINE(
            'ACCOUNT CLASS CREATED - PENDING AUTHORIZATION: '
            || P_ACCOUNT_CLASS
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO SP_CREATE_ACCOUNT_CLASS;

            RAISE_APPLICATION_ERROR(
                -20001,
                'Account class already exists: ' || P_ACCOUNT_CLASS
            );

        WHEN OTHERS THEN
            ROLLBACK TO SP_CREATE_ACCOUNT_CLASS;
            RAISE;

    END CREATE_ACCOUNT_CLASS;


    ------------------------------------------------------------
    -- CREATE CUSTOMER ACCOUNT
    ------------------------------------------------------------
    PROCEDURE CREATE_ACCOUNT (
        P_BRANCH_CODE          IN STTM_CUST_ACCOUNT.BRANCH_CODE%TYPE,
        P_CUST_AC_NO           IN STTM_CUST_ACCOUNT.CUST_AC_NO%TYPE,
        P_CUST_NO              IN STTM_CUST_ACCOUNT.CUST_NO%TYPE,
        P_CCY                  IN STTM_CUST_ACCOUNT.CCY%TYPE,
        P_ACCOUNT_CLASS        IN STTM_CUST_ACCOUNT.ACCOUNT_CLASS%TYPE,
        P_AC_DESC              IN STTM_CUST_ACCOUNT.AC_DESC%TYPE,
        P_JOINT_AC_INDICATOR   IN STTM_CUST_ACCOUNT.JOINT_AC_INDICATOR%TYPE DEFAULT 'S',
        P_AC_OPEN_DATE         IN STTM_CUST_ACCOUNT.AC_OPEN_DATE%TYPE DEFAULT NULL,
        P_AC_STMT_DAY          IN STTM_CUST_ACCOUNT.AC_STMT_DAY%TYPE DEFAULT 1,
        P_AC_STMT_CYCLE        IN STTM_CUST_ACCOUNT.AC_STMT_CYCLE%TYPE DEFAULT 'M',
        P_AC_STMT_TYPE         IN STTM_CUST_ACCOUNT.AC_STMT_TYPE%TYPE DEFAULT 'S',
        P_CHEQUE_BOOK_FACILITY IN STTM_CUST_ACCOUNT.CHEQUE_BOOK_FACILITY%TYPE DEFAULT 'N',
        P_ATM_FACILITY         IN STTM_CUST_ACCOUNT.ATM_FACILITY%TYPE DEFAULT 'Y',
        P_PASSBOOK_FACILITY    IN STTM_CUST_ACCOUNT.PASSBOOK_FACILITY%TYPE DEFAULT 'N',
        P_OFFLINE_LIMIT        IN STTM_CUST_ACCOUNT.OFFLINE_LIMIT%TYPE DEFAULT 0,
        P_MIN_REQD_BAL         IN STTM_CUST_ACCOUNT.MIN_REQD_BAL%TYPE DEFAULT 0,
        P_ACCOUNT_TYPE         IN STTM_CUST_ACCOUNT.ACCOUNT_TYPE%TYPE DEFAULT 'S',
        P_MEDIA                IN STTM_CUST_ACCOUNT.MEDIA%TYPE DEFAULT 'MOBILE',
        P_MAKER_ID             IN STTM_CUST_ACCOUNT.MAKER_ID%TYPE DEFAULT NULL
    ) IS

        L_CUSTOMER_BRANCH STTM_CUSTOMER.LOCAL_BRANCH%TYPE;
        L_BRANCH_CODE     STTM_BRANCH.BRANCH_CODE%TYPE;
        L_ACCOUNT_CLASS   STTM_ACCOUNT_CLASS.ACCOUNT_CLASS%TYPE;
        L_ACCOUNT_COUNT   NUMBER;

    BEGIN

        SAVEPOINT SP_CREATE_ACCOUNT;

        --------------------------------------------------------
        -- 1. Validate mandatory fields
        --------------------------------------------------------
        IF P_BRANCH_CODE IS NULL
           OR P_CUST_AC_NO IS NULL
           OR P_CUST_NO IS NULL
           OR P_CCY IS NULL
           OR P_ACCOUNT_CLASS IS NULL
           OR P_AC_DESC IS NULL
        THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Required customer account information is missing.'
            );
        END IF;

        --------------------------------------------------------
        -- 2. Validate account limits
        --------------------------------------------------------
        IF NVL(P_OFFLINE_LIMIT, 0) < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'Offline limit cannot be negative.'
            );
        END IF;

        IF NVL(P_MIN_REQD_BAL, 0) < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20009,
                'Minimum required balance cannot be negative.'
            );
        END IF;

        IF P_AC_STMT_DAY IS NOT NULL
           AND (P_AC_STMT_DAY < 1 OR P_AC_STMT_DAY > 31)
        THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'Statement day must be between 1 and 31.'
            );
        END IF;

        --------------------------------------------------------
        -- 3. Validate customer CIF
        --------------------------------------------------------
        BEGIN

            SELECT LOCAL_BRANCH
              INTO L_CUSTOMER_BRANCH
              FROM STTM_CUSTOMER
             WHERE CUSTOMER_NO = P_CUST_NO
               AND RECORD_STAT = 'O'
               AND AUTH_STAT = 'A';

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20004,
                    'Customer CIF does not exist or is not authorized.'
                );
        END;

        --------------------------------------------------------
        -- 4. Validate branch
        --------------------------------------------------------
        BEGIN

            SELECT BRANCH_CODE
              INTO L_BRANCH_CODE
              FROM STTM_BRANCH
             WHERE BRANCH_CODE = P_BRANCH_CODE;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20007,
                    'Account opening branch does not exist.'
                );
        END;

        --------------------------------------------------------
        -- 5. Validate account class
        --------------------------------------------------------
        BEGIN

            SELECT ACCOUNT_CLASS
              INTO L_ACCOUNT_CLASS
              FROM STTM_ACCOUNT_CLASS
             WHERE ACCOUNT_CLASS = P_ACCOUNT_CLASS
               AND RECORD_STAT = 'O'
               AND AUTH_STAT = 'A';

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20005,
                    'Authorized account class not found.'
                );
        END;

        --------------------------------------------------------
        -- 6. Check duplicate account
        --------------------------------------------------------
        SELECT COUNT(*)
          INTO L_ACCOUNT_COUNT
          FROM STTM_CUST_ACCOUNT
         WHERE BRANCH_CODE = P_BRANCH_CODE
           AND CUST_AC_NO = P_CUST_AC_NO;

        IF L_ACCOUNT_COUNT > 0 THEN

            RAISE_APPLICATION_ERROR(
                -20006,
                'Customer account already exists: ' || P_CUST_AC_NO
            );

        END IF;

        --------------------------------------------------------
        -- 7. Validate facility flags
        --------------------------------------------------------
        IF NVL(P_CHEQUE_BOOK_FACILITY, 'N') NOT IN ('Y', 'N')
           OR NVL(P_ATM_FACILITY, 'N') NOT IN ('Y', 'N')
           OR NVL(P_PASSBOOK_FACILITY, 'N') NOT IN ('Y', 'N')
        THEN
            RAISE_APPLICATION_ERROR(
                -20012,
                'Invalid account facility configuration.'
            );
        END IF;

        --------------------------------------------------------
        -- 8. Insert into STTM_CUST_ACCOUNT
        --------------------------------------------------------
        INSERT INTO STTM_CUST_ACCOUNT (

            BRANCH_CODE,
            CUST_AC_NO,
            AC_DESC,
            CUST_NO,
            CCY,
            ACCOUNT_CLASS,

            AC_STAT_NO_DR,
            AC_STAT_NO_CR,
            AC_STAT_BLOCK,
            AC_STAT_STOP_PAY,
            AC_STAT_DORMANT,
            JOINT_AC_INDICATOR,

            AC_OPEN_DATE,
            AC_STMT_DAY,
            AC_STMT_CYCLE,
            ALT_AC_NO,

            CHEQUE_BOOK_FACILITY,
            ATM_FACILITY,
            PASSBOOK_FACILITY,
            AC_STMT_TYPE,

            DR_HO_LINE,
            CR_HO_LINE,
            CR_CB_LINE,
            DR_CB_LINE,
            SUBLIMIT,
            UNCOLL_FUNDS_LIMIT,

            AC_STAT_FROZEN,
            PREVIOUS_STATEMENT_DATE,
            PREVIOUS_STATEMENT_BALANCE,
            PREVIOUS_STATEMENT_NO,

            TOD_LIMIT_START_DATE,
            TOD_LIMIT_END_DATE,
            TOD_LIMIT,

            NOMINEE1,
            NOMINEE2,
            DR_GL,
            CR_GL,

            RECORD_STAT,
            AUTH_STAT,
            MOD_NO,
            MAKER_ID,
            MAKER_DT_STAMP,
            CHECKER_ID,
            CHECKER_DT_STAMP,
            ONCE_AUTH,

            LIMIT_CCY,
            LINE_ID,
            OFFLINE_LIMIT,
            CAS_ACCOUNT,

            ACY_OPENING_BAL,
            LCY_OPENING_BAL,
            ACY_TODAY_TOVER_DR,
            LCY_TODAY_TOVER_DR,
            ACY_TODAY_TOVER_CR,
            LCY_TODAY_TOVER_CR,

            ACY_TANK_CR,
            ACY_TANK_DR,
            LCY_TANK_CR,
            LCY_TANK_DR,

            ACY_TOVER_CR,
            LCY_TOVER_CR,
            ACY_CURR_BALANCE,
            LCY_CURR_BALANCE,

            ACY_BLOCKED_AMOUNT,
            ACY_AVL_BAL,
            ACY_UNAUTH_DR,
            ACY_UNAUTH_CR,
            ACY_UNCOLLECTED,

            TOD_START_DATE,
            TOD_END_DATE,
            DORMANCY_DATE,
            DORMANCY_DAYS,

            HAS_TOV,
            IBAN_AC_NO,
            ACCOUNT_TYPE,
            MIN_REQD_BAL,
            ACC_STATUS,
            STATUS_SINCE,
            DORMANT_PARAM,
            MEDIA

        )
        VALUES (

            -- 1-6: Account identification
            P_BRANCH_CODE,
            P_CUST_AC_NO,
            P_AC_DESC,
            P_CUST_NO,
            P_CCY,
            P_ACCOUNT_CLASS,

            -- 7-12: Account status
            'N',
            'N',
            'N',
            'N',
            'N',
            NVL(P_JOINT_AC_INDICATOR, 'S'),

            -- 13-16: Account opening and statement
            NVL(P_AC_OPEN_DATE, TRUNC(SYSDATE)),
            NVL(P_AC_STMT_DAY, 1),
            NVL(P_AC_STMT_CYCLE, 'M'),
            NULL,

            -- 17-20: Facilities
            NVL(P_CHEQUE_BOOK_FACILITY, 'N'),
            NVL(P_ATM_FACILITY, 'Y'),
            NVL(P_PASSBOOK_FACILITY, 'N'),
            NVL(P_AC_STMT_TYPE, 'S'),

            -- 21-26: Reporting and limits
            NULL,
            NULL,
            NULL,
            NULL,
            NULL,
            NULL,

            -- 27-33: Frozen status and TOD
            'N',
            NULL,
            NULL,
            NULL,
            NULL,
            NULL,
            0,

            -- 34-37: Nominee and GL
            NULL,
            NULL,
            NULL,
            NULL,

            -- 38-45: Authorization and audit
            'O',
            'U',
            1,
            NVL(P_MAKER_ID, USER),
            SYSDATE,
            NULL,
            NULL,
            'N',

            -- 46-49: Limits and CAS
            NULL,
            NULL,
            NVL(P_OFFLINE_LIMIT, 0),
            'N',

            -- 50-55: Initial balances and turnover
            0,
            0,
            0,
            0,
            0,
            0,

            -- 56-61: Tank and turnover
            0,
            0,
            0,
            0,
            0,
            0,

            -- 62-68: Current balances
            0,
            0,
            0,
            0,
            0,
            0,
            0,

            -- 69-72: TOD and dormancy
            NULL,
            NULL,
            NULL,
            NULL,

            -- 73-80: Final account configuration
            'N',
            NULL,
            NVL(P_ACCOUNT_TYPE, 'S'),
            NVL(P_MIN_REQD_BAL, 0),
            'NORM',
            TRUNC(SYSDATE),
            NULL,
            NVL(P_MEDIA, 'MOBILE')

        );

        --------------------------------------------------------
        -- 9. Display account creation information
        --------------------------------------------------------
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('CUSTOMER ACCOUNT CREATED');
        DBMS_OUTPUT.PUT_LINE('PENDING AUTHORIZATION');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            'Account Number : ' || P_CUST_AC_NO
        );

        DBMS_OUTPUT.PUT_LINE(
            'Customer       : ' || P_CUST_NO
        );

        DBMS_OUTPUT.PUT_LINE(
            'Branch         : ' || P_BRANCH_CODE
        );

        DBMS_OUTPUT.PUT_LINE(
            'Currency       : ' || P_CCY
        );

        DBMS_OUTPUT.PUT_LINE(
            'Account Class  : ' || P_ACCOUNT_CLASS
        );

        DBMS_OUTPUT.PUT_LINE(
            'Record Status  : O'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Auth Status    : U'
        );

        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION

        WHEN DUP_VAL_ON_INDEX THEN

            ROLLBACK TO SP_CREATE_ACCOUNT;

            RAISE_APPLICATION_ERROR(
                -20006,
                'Customer account already exists: ' || P_CUST_AC_NO
            );

        WHEN OTHERS THEN

            ROLLBACK TO SP_CREATE_ACCOUNT;

            RAISE;

    END CREATE_ACCOUNT;

END PKG_ACCOUNT_MAINTENANCE;
/
