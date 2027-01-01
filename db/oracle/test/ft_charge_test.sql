-- Charges and tax of a transfer, and retries with the same source reference.
DECLARE
    L_REF VARCHAR2(30);
    L     VARCHAR2(4000);
@@lib.sql

    PROCEDURE SET_FEE(P_BASIS IN VARCHAR2, P_AMOUNT IN NUMBER, P_RATE IN NUMBER DEFAULT 0,
                      P_MIN IN NUMBER DEFAULT NULL, P_MAX IN NUMBER DEFAULT NULL, P_TAX IN VARCHAR2 DEFAULT 'Y') IS
    BEGIN
        UPDATE FTTM_CHARGE
           SET CHARGE_BASIS = P_BASIS, CHARGE_AMOUNT = P_AMOUNT, CHARGE_RATE = P_RATE, MIN_CHARGE = P_MIN, MAX_CHARGE = P_MAX
         WHERE CHARGE_CODE IN ('IFCK', 'IFCU');
        UPDATE FTTM_PRODUCT SET CHARGE_REQUIRED = 'Y', TAX_REQUIRED = P_TAX WHERE PRODUCT_CODE IN ('IFTK', 'IFTU');
    END SET_FEE;

    FUNCTION CHARGE_OF(P_REF IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT M.CHARGE_AMOUNT || '=' || MAX(C.CHARGE_AMOUNT) || '+' || MAX(T.TAX_AMOUNT) || ' ' || MAX(C.CHARGE_STATUS) || MAX(T.TAX_STATUS)
          INTO L
          FROM FTTB_CONTRACT_MASTER M
          LEFT JOIN FTTB_CONTRACT_CHARGES C ON C.CONTRACT_REF_NO = M.CONTRACT_REF_NO
          LEFT JOIN FTTB_TAX_DETAILS T ON T.CONTRACT_REF_NO = M.CONTRACT_REF_NO
         WHERE M.CONTRACT_REF_NO = P_REF GROUP BY M.CHARGE_AMOUNT;
        RETURN L;
    END CHARGE_OF;

    FUNCTION ENTRIES(P_REF IN VARCHAR2, P_EVENT IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        SELECT LISTAGG(DRCR_IND || ' ' || AC_NO || ' ' || FCY_AMOUNT || ' ' || AMOUNT_TAG, '; ') WITHIN GROUP (ORDER BY ENTRY_SEQ_NO)
          INTO L FROM ACTB_DAILY_LOG WHERE TRN_REF_NO = P_REF AND EVENT = P_EVENT;
        RETURN L;
    END ENTRIES;

    FUNCTION CONTRACTS RETURN NUMBER IS
        N NUMBER;
    BEGIN
        SELECT COUNT(*) INTO N FROM FTTB_CONTRACT_MASTER WHERE DR_ACCOUNT = C_A;
        RETURN N;
    END CONTRACTS;
BEGIN
    SAVEPOINT START_;
    -- With the setup as installed nothing is charged.
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    ENTER('F0', 100);
    EQ('no charge by default', CHARGE_OF(G_REF), '0=+ ');
    ROLLBACK TO START_;

    -- A flat fee of 10 and 10 percent tax on it, in both currencies
    FOR R IN (SELECT 'KHR' CCY, '411000002' FEE_GL, '221000002' TAX_GL FROM DUAL UNION ALL
              SELECT 'USD', '411000003', '221000003' FROM DUAL) LOOP
        NEW_ACCOUNT(C_A, R.CCY); NEW_ACCOUNT(C_B, R.CCY);
        SET_FEE('F', 10);
        ENTER('F1', 889.01, R.CCY);  EQ(R.CCY || ' fee does not fit in the balance', G_CODE, 'FT-022');
        ENTER('F1', 889, R.CCY); L_REF := G_REF;
        EQ(R.CCY || ' amount and fee are all that is left', G_CODE, NULL);
        EQ(R.CCY || ' fee stored', CHARGE_OF(L_REF), '11=10+1 UU');
        EQ(R.CCY || ' fee held', ACCOUNT_STATE(C_A), '1000/900/0');
        AUTHORIZE(L_REF);
        EQ(R.CCY || ' authorize', G_CODE, NULL);
        EQ(R.CCY || ' A pays the fee', ACCOUNT_STATE(C_A), '100/0/0');
        EQ(R.CCY || ' B gets the amount', ACCOUNT_STATE(C_B), '1889/0/0');
        EQ(R.CCY || ' fee authorized', CHARGE_OF(L_REF), '11=10+1 AA');
        EQ(R.CCY || ' entries', ENTRIES(L_REF, 'LIQD'),
            'D ' || C_A || ' 889 AMT_EQUIV; C ' || C_B || ' 889 TFR_AMT; D ' || C_A || ' 10 CHARGE; C ' || R.FEE_GL
            || ' 10 CHARGE; D ' || C_A || ' 1 TAX; C ' || R.TAX_GL || ' 1 TAX');

        -- The setup may change before the reversal; what was posted comes back.
        SET_FEE('F', 99);
        SAVEPOINT POSTED;
        REVERSE_(L_REF);
        EQ(R.CCY || ' reverse', G_CODE, NULL);
        EQ(R.CCY || ' A gets the fee back', ACCOUNT_STATE(C_A), '1000/0/0');
        EQ(R.CCY || ' fee reversed', CHARGE_OF(L_REF), '11=10+1 RR');
        ROLLBACK TO POSTED;
        DECLARE
            K FTPKS_FTDTRONL_MAIN.TY_FTDTRONL;
        BEGIN
            K.CONTRACT_REF_NO := L_REF; K.CHECKER_ID := C_CHECKER; K.KEEP_CHARGES := 'Y';
            RUN_MAIN(FTPKS_FTDTRONL_MAIN.C_REVERSE, K);
        END;
        EQ(R.CCY || ' reverse, bank keeps the fee', G_CODE, NULL);
        EQ(R.CCY || ' A gets only the amount back', ACCOUNT_STATE(C_A), '989/0/0');
        EQ(R.CCY || ' fee stays', CHARGE_OF(L_REF), '11=10+1 AA');
        ROLLBACK TO START_;
    END LOOP;

    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    SET_FEE('F', 10);
    ENTER('F2', 100); L_REF := G_REF; REJECT(L_REF);
    EQ('reject releases the fee', ACCOUNT_STATE(C_A), '1000/0/0');
    EQ('rejected fee', CHARGE_OF(L_REF), '11=10+1 RR');

    SET_FEE('P', 0, 0.01, 2, 5);
    ENTER('P1', 100);  EQ('percentage below the minimum', CHARGE_OF(G_REF), '2.2=2+.2 UU');
    ENTER('P2', 333);  EQ('percentage, rounded', CHARGE_OF(G_REF), '3.66=3.33+.33 UU');
    SET_FEE('P', 0, 0.05, 2, 5);
    ENTER('P3', 200);  EQ('percentage above the maximum', CHARGE_OF(G_REF), '5.5=5+.5 UU');
    SET_FEE('F', 10, P_TAX => 'N');
    ENTER('P4', 1);    EQ('fee without tax', CHARGE_OF(G_REF), '10=10+ U');
    SAVEPOINT WRONG;
    SET_FEE('U', 10);                                                    ENTER('W', 1); EQ('unknown basis', G_CODE, 'FT-012');
    SET_FEE('F', 10); UPDATE FTTM_CHARGE SET CR_GL_CODE = '410100';      ENTER('W', 1); EQ('GL does not exist', G_CODE, 'FT-012');
    ROLLBACK TO WRONG;
    SET_FEE('F', 10); UPDATE FTTM_TAX SET EXPIRY_DATE = STPKS_BRANCH_DAY.FN_TODAY('001') - 1; ENTER('W', 1); EQ('tax expired', G_CODE, 'FT-012');
    ROLLBACK TO START_;

    -- Retries
    NEW_ACCOUNT(C_A); NEW_ACCOUNT(C_B);
    ENTER('R1', 500); L_REF := G_REF;
    ENTER('R1', 500);           EQ('retry, although 500 more would not fit', G_CODE, NULL);
    EQ('retry returns the first transfer', G_REF, L_REF);
    ENTER('R1', 500, P_VALUE_DATE => TODAY); EQ('retry with the date written out', G_REF, L_REF);
    EQ('held once', ACCOUNT_STATE(C_A), '1000/500/0');
    ENTER('R1', 499);           EQ('other amount', G_CODE, 'FT-017');
    ENTER('R1', 500, P_MAKER => C_CHECKER); EQ('other maker', G_CODE, 'FT-017');
    AUTHORIZE(L_REF);
    ENTER('R1', 500);           EQ('retry after posting', G_REF, L_REF);
    EQ('paid once', ACCOUNT_STATE(C_A), '500/0/0');
    EQ('one contract', CONTRACTS, 1);

    FINISH('ft_charge_test');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
