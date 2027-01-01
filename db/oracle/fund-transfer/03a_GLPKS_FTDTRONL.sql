-- General ledger of FTDTRONL: which GL may be used, the journal, and the GL balances. The name is ours.
CREATE OR REPLACE PACKAGE GLPKS_FTDTRONL AS

    TYPE TY_LINE IS RECORD(
        LINE_NO         NUMBER,
        BRANCH_CODE     VARCHAR2(3),
        GL_CODE         VARCHAR2(20),
        DRCR            VARCHAR2(1),
        FCY_AMOUNT      NUMBER(22,3),
        LCY_AMOUNT      NUMBER(22,3),
        ACCOUNT_NO      VARCHAR2(20),   -- Customer account behind the GL, if there is one
        CUSTOMER_NO     VARCHAR2(20)
    );
    TYPE TY_LINES IS TABLE OF TY_LINE INDEX BY PLS_INTEGER;

    -- An open, authorized leaf GL that takes this currency. FALSE for a null or unknown GL.
    FUNCTION FN_IS_USABLE(P_GL_CODE IN VARCHAR2, P_CCY IN VARCHAR2) RETURN BOOLEAN;

    -- The GLs that keep two branches in balance when the debit is in one and the credit in the other:
    -- the debit branch owes P_DUE_TO, the credit branch is owed P_DUE_FROM. FALSE if not set up.
    FUNCTION FN_INTERBRANCH_GLS(
        P_DR_BRANCH IN  VARCHAR2,
        P_CR_BRANCH IN  VARCHAR2,
        P_CCY       IN  VARCHAR2,
        P_DUE_TO    OUT VARCHAR2,
        P_DUE_FROM  OUT VARCHAR2
    ) RETURN BOOLEAN;

    -- Writes one journal and updates the GL balances. Raises an error unless debit equals credit in
    -- every branch. Locks GL balances until the commit, so call it as late as possible.
    PROCEDURE PR_POST(
        P_REF       IN VARCHAR2,
        P_BRANCH    IN VARCHAR2,
        P_CCY       IN VARCHAR2,
        P_USER_ID   IN VARCHAR2,
        P_NARRATIVE IN VARCHAR2,
        P_LINES     IN TY_LINES
    );

END GLPKS_FTDTRONL;
/
CREATE OR REPLACE PACKAGE BODY GLPKS_FTDTRONL AS

    FUNCTION FN_IS_USABLE(P_GL_CODE IN VARCHAR2, P_CCY IN VARCHAR2) RETURN BOOLEAN IS
        L_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO L_COUNT
          FROM GLTM_GLMASTER
         WHERE GL_CODE = P_GL_CODE
           AND LEAF = 'Y'
           AND NVL(BLOCK, 'N') = 'N'
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A'
           AND (NVL(CCY_RES, 'N') = 'N' OR RES_CCY = P_CCY);
        RETURN L_COUNT = 1;
    END FN_IS_USABLE;

    FUNCTION FN_INTERBRANCH_GLS(
        P_DR_BRANCH IN  VARCHAR2,
        P_CR_BRANCH IN  VARCHAR2,
        P_CCY       IN  VARCHAR2,
        P_DUE_TO    OUT VARCHAR2,
        P_DUE_FROM  OUT VARCHAR2
    ) RETURN BOOLEAN IS
        -- The setup holds one GL for all currencies; a GL of another currency gives way to the branch parameter.
        FUNCTION FN_FOR_CCY(P_GL_CODE IN VARCHAR2, P_BRANCH IN VARCHAR2, P_PARAM IN VARCHAR2) RETURN VARCHAR2 IS
            L_GL VARCHAR2(255);
        BEGIN
            IF FN_IS_USABLE(P_GL_CODE, P_CCY) THEN
                RETURN P_GL_CODE;
            END IF;
            SELECT MAX(PARAM_VALUE)
              INTO L_GL
              FROM FTTM_BRANCH_PARAM
             WHERE BRANCH_CODE = P_BRANCH
               AND PARAM_CODE = P_PARAM || P_CCY
               AND RECORD_STAT = 'O'
               AND AUTH_STAT = 'A';
            RETURN CASE WHEN FN_IS_USABLE(L_GL, P_CCY) THEN L_GL END;
        END FN_FOR_CCY;
    BEGIN
        SELECT CASE BRANCH_1 WHEN P_DR_BRANCH THEN DUE_TO_BRANCH2 ELSE DUE_TO_BRANCH1 END,
               CASE BRANCH_1 WHEN P_DR_BRANCH THEN DUE_FROM_BRANCH1 ELSE DUE_FROM_BRANCH2 END
          INTO P_DUE_TO, P_DUE_FROM
          FROM ACTM_IB_SETUP
         WHERE BRANCH_1 = LEAST(P_DR_BRANCH, P_CR_BRANCH)
           AND BRANCH_2 = GREATEST(P_DR_BRANCH, P_CR_BRANCH)
           AND RECORD_STAT = 'O'
           AND AUTH_STAT = 'A';
        P_DUE_TO   := FN_FOR_CCY(P_DUE_TO, P_DR_BRANCH, 'IB_DUE_TO_GL_');
        P_DUE_FROM := FN_FOR_CCY(P_DUE_FROM, P_CR_BRANCH, 'IB_DUE_FROM_GL_');
        RETURN P_DUE_TO IS NOT NULL AND P_DUE_FROM IS NOT NULL;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN FALSE;
    END FN_INTERBRANCH_GLS;

    -- GL balance of the period and of the day, by the business date of the branch. Closing balance is opening + debit - credit.
    PROCEDURE UPDATE_BALANCE(
        P_BRANCH IN VARCHAR2, P_GL_CODE IN VARCHAR2, P_CCY IN VARCHAR2,
        P_DEBIT IN NUMBER, P_CREDIT IN NUMBER
    ) IS
        L_DATE     DATE        := STPKS_BRANCH_DAY.FN_TODAY(P_BRANCH);
        L_FIN_YEAR VARCHAR2(4) := TO_CHAR(L_DATE, 'YYYY');
        L_PERIOD   VARCHAR2(2) := TO_CHAR(L_DATE, 'MM');
        L_OPENING  NUMBER;

        PROCEDURE LOCK_BALANCE IS
        BEGIN
            SELECT CLOSING_BALANCE
              INTO L_OPENING
              FROM GLTB_ACCOUNT_BALANCE
             WHERE BRANCH_CODE = P_BRANCH AND GL_CODE = P_GL_CODE AND CURRENCY_CODE = P_CCY
               AND FINANCIAL_YEAR = L_FIN_YEAR AND PERIOD_CODE = L_PERIOD
               FOR UPDATE WAIT 10;
        END LOCK_BALANCE;
    BEGIN
        BEGIN
            LOCK_BALANCE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                -- First posting of the period: carry the last closing balance forward. If another
                -- session does the same, the insert waits for it and then finds the row.
                BEGIN
                    INSERT INTO GLTB_ACCOUNT_BALANCE(
                        BRANCH_CODE, GL_CODE, CURRENCY_CODE, FINANCIAL_YEAR, PERIOD_CODE,
                        OPENING_BALANCE, PERIOD_DEBIT, PERIOD_CREDIT, CLOSING_BALANCE, LAST_UPDATED
                    )
                    SELECT P_BRANCH, P_GL_CODE, P_CCY, L_FIN_YEAR, L_PERIOD, BALANCE, 0, 0, BALANCE, SYSDATE
                      FROM (SELECT NVL(MAX(CLOSING_BALANCE) KEEP (
                                       DENSE_RANK LAST ORDER BY FINANCIAL_YEAR, PERIOD_CODE), 0) BALANCE
                              FROM GLTB_ACCOUNT_BALANCE
                             WHERE BRANCH_CODE = P_BRANCH AND GL_CODE = P_GL_CODE AND CURRENCY_CODE = P_CCY
                               AND FINANCIAL_YEAR || PERIOD_CODE < L_FIN_YEAR || L_PERIOD);
                EXCEPTION
                    WHEN DUP_VAL_ON_INDEX THEN NULL;
                END;
                LOCK_BALANCE;
        END;

        UPDATE GLTB_ACCOUNT_BALANCE
           SET PERIOD_DEBIT    = PERIOD_DEBIT + P_DEBIT,
               PERIOD_CREDIT   = PERIOD_CREDIT + P_CREDIT,
               CLOSING_BALANCE = CLOSING_BALANCE + P_DEBIT - P_CREDIT,
               LAST_UPDATED    = SYSDATE
         WHERE BRANCH_CODE = P_BRANCH AND GL_CODE = P_GL_CODE AND CURRENCY_CODE = P_CCY
           AND FINANCIAL_YEAR = L_FIN_YEAR AND PERIOD_CODE = L_PERIOD;

        MERGE INTO GLTB_BALANCE_HISTORY H
        USING (SELECT P_BRANCH BRANCH_CODE, P_GL_CODE GL_CODE, P_CCY CURRENCY_CODE, L_DATE BALANCE_DATE
                 FROM DUAL) S
           ON (H.BRANCH_CODE = S.BRANCH_CODE AND H.GL_CODE = S.GL_CODE
               AND H.CURRENCY_CODE = S.CURRENCY_CODE AND H.BALANCE_DATE = S.BALANCE_DATE)
        WHEN MATCHED THEN UPDATE SET
            H.DEBIT_MOVEMENT  = H.DEBIT_MOVEMENT + P_DEBIT,
            H.CREDIT_MOVEMENT = H.CREDIT_MOVEMENT + P_CREDIT,
            H.CLOSING_BALANCE = L_OPENING + P_DEBIT - P_CREDIT
        WHEN NOT MATCHED THEN INSERT(
            BRANCH_CODE, GL_CODE, CURRENCY_CODE, BALANCE_DATE, OPENING_BALANCE,
            DEBIT_MOVEMENT, CREDIT_MOVEMENT, CLOSING_BALANCE, CREATED_ON
        ) VALUES(
            S.BRANCH_CODE, S.GL_CODE, S.CURRENCY_CODE, S.BALANCE_DATE, L_OPENING,
            P_DEBIT, P_CREDIT, L_OPENING + P_DEBIT - P_CREDIT, SYSDATE
        );
    END UPDATE_BALANCE;

    PROCEDURE PR_POST(
        P_REF       IN VARCHAR2,
        P_BRANCH    IN VARCHAR2,
        P_CCY       IN VARCHAR2,
        P_USER_ID   IN VARCHAR2,
        P_NARRATIVE IN VARCHAR2,
        P_LINES     IN TY_LINES
    ) IS
        TYPE TY_MOVEMENT IS RECORD(
            BRANCH_CODE VARCHAR2(3), GL_CODE VARCHAR2(20), DEBIT NUMBER := 0, CREDIT NUMBER := 0);
        TYPE TY_MOVEMENTS IS TABLE OF TY_MOVEMENT INDEX BY VARCHAR2(30);
        TYPE TY_NET IS TABLE OF NUMBER INDEX BY VARCHAR2(10);
        L_MOVEMENTS  TY_MOVEMENTS;
        L_NET        TY_NET;
        L_KEY        VARCHAR2(30);
        L_TOTAL      NUMBER := 0;
        L_DATE       DATE   := STPKS_BRANCH_DAY.FN_TODAY(P_BRANCH);
        L_JOURNAL_NO VARCHAR2(16);

        PROCEDURE ADD_NET(P_KEY IN VARCHAR2, P_AMOUNT IN NUMBER) IS
        BEGIN
            L_NET(P_KEY) := CASE WHEN L_NET.EXISTS(P_KEY) THEN L_NET(P_KEY) ELSE 0 END + P_AMOUNT;
        END ADD_NET;
    BEGIN
        FOR I IN 1 .. P_LINES.COUNT LOOP
            IF NOT FN_IS_USABLE(P_LINES(I).GL_CODE, P_CCY) THEN
                RAISE_APPLICATION_ERROR(
                    -20051, 'GL ' || NVL(P_LINES(I).GL_CODE, '(none)') || ' cannot be used for ' || P_CCY || '.');
            END IF;
            L_KEY := P_LINES(I).BRANCH_CODE || '/' || P_LINES(I).GL_CODE;
            IF NOT L_MOVEMENTS.EXISTS(L_KEY) THEN
                L_MOVEMENTS(L_KEY).BRANCH_CODE := P_LINES(I).BRANCH_CODE;
                L_MOVEMENTS(L_KEY).GL_CODE     := P_LINES(I).GL_CODE;
            END IF;
            IF P_LINES(I).DRCR = 'D' THEN
                L_TOTAL := L_TOTAL + P_LINES(I).FCY_AMOUNT;
                L_MOVEMENTS(L_KEY).DEBIT := L_MOVEMENTS(L_KEY).DEBIT + P_LINES(I).FCY_AMOUNT;
                ADD_NET(P_LINES(I).BRANCH_CODE || ' FCY', P_LINES(I).FCY_AMOUNT);
                ADD_NET(P_LINES(I).BRANCH_CODE || ' LCY', P_LINES(I).LCY_AMOUNT);
            ELSE
                L_MOVEMENTS(L_KEY).CREDIT := L_MOVEMENTS(L_KEY).CREDIT + P_LINES(I).FCY_AMOUNT;
                ADD_NET(P_LINES(I).BRANCH_CODE || ' FCY', -P_LINES(I).FCY_AMOUNT);
                ADD_NET(P_LINES(I).BRANCH_CODE || ' LCY', -P_LINES(I).LCY_AMOUNT);
            END IF;
        END LOOP;

        L_KEY := L_NET.FIRST;
        IF L_KEY IS NULL THEN
            RAISE_APPLICATION_ERROR(-20053, 'Nothing to post for ' || P_REF || '.');
        END IF;
        WHILE L_KEY IS NOT NULL LOOP
            IF L_NET(L_KEY) <> 0 THEN
                RAISE_APPLICATION_ERROR(-20052, 'Debit and credit differ in branch ' || L_KEY || '.');
            END IF;
            L_KEY := L_NET.NEXT(L_KEY);
        END LOOP;

        L_JOURNAL_NO := 'GL' || TO_CHAR(L_DATE, 'YYMMDD') || LPAD(FTSQ_GL_JOURNAL.NEXTVAL, 8, '0');
        INSERT INTO GLTB_JOURNAL_HEADER(
            JOURNAL_NO, BRANCH_CODE, JOURNAL_DATE, CURRENCY_CODE, TOTAL_DEBIT, TOTAL_CREDIT,
            JOURNAL_STATUS, SOURCE_CODE, RELATED_REF_NO, NARRATIVE, MAKER_ID, MAKER_DT_STAMP
        ) VALUES(
            L_JOURNAL_NO, P_BRANCH, L_DATE, P_CCY, L_TOTAL, L_TOTAL,
            'POSTED', 'FT', P_REF, P_NARRATIVE, P_USER_ID, SYSDATE
        );
        FORALL I IN 1 .. P_LINES.COUNT
            INSERT INTO GLTB_JOURNAL_DETAIL(
                JOURNAL_NO, LINE_NO, BRANCH_CODE, GL_CODE, CURRENCY_CODE, DR_CR, FCY_AMOUNT,
                LCY_AMOUNT, RELATED_ACCOUNT, RELATED_CUSTOMER, REFERENCE_NO, LINE_NARRATIVE
            ) VALUES(
                L_JOURNAL_NO, P_LINES(I).LINE_NO, P_LINES(I).BRANCH_CODE, P_LINES(I).GL_CODE, P_CCY,
                P_LINES(I).DRCR, P_LINES(I).FCY_AMOUNT, P_LINES(I).LCY_AMOUNT, P_LINES(I).ACCOUNT_NO,
                P_LINES(I).CUSTOMER_NO, P_REF, P_NARRATIVE
            );

        -- Once per GL and in key order, so that transfers between the same GLs cannot deadlock.
        L_KEY := L_MOVEMENTS.FIRST;
        WHILE L_KEY IS NOT NULL LOOP
            UPDATE_BALANCE(
                L_MOVEMENTS(L_KEY).BRANCH_CODE, L_MOVEMENTS(L_KEY).GL_CODE, P_CCY,
                L_MOVEMENTS(L_KEY).DEBIT, L_MOVEMENTS(L_KEY).CREDIT);
            L_KEY := L_MOVEMENTS.NEXT(L_KEY);
        END LOOP;
    END PR_POST;

END GLPKS_FTDTRONL;
/
