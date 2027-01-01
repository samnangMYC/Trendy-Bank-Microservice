CREATE OR REPLACE PACKAGE FCUBS_SWIFT_LAB_PKG AS

    PROCEDURE VALIDATE_INBOUND(p_dcn IN VARCHAR2);
    PROCEDURE VALIDATE_OUTBOUND(p_dcn IN VARCHAR2);
    PROCEDURE AUTHORIZE_OUTBOUND(p_dcn IN VARCHAR2, p_checker_id IN VARCHAR2);
    PROCEDURE MARK_OUTBOUND_HANDOFF(p_dcn IN VARCHAR2, p_actor IN VARCHAR2);
    PROCEDURE RECORD_ACK_NACK(p_dcn IN VARCHAR2, p_ack_nack IN VARCHAR2, p_actor IN VARCHAR2);
END FCUBS_SWIFT_LAB_PKG;
/
CREATE OR REPLACE PACKAGE BODY FCUBS_SWIFT_LAB_PKG AS


    PROCEDURE VALIDATE_INBOUND(p_dcn IN VARCHAR2) IS
        l_sender   MSTB_DLY_MSG_IN.SENDER%TYPE;
        l_type     MSTB_DLY_MSG_IN.SWIFT_MSG_TYPE%TYPE;
        l_media    MSTB_DLY_MSG_IN.MEDIA%TYPE;
        l_branch   MSTB_DLY_MSG_IN.BRANCH%TYPE;
        l_ccy      MSTB_DLY_MSG_IN.CCY%TYPE;
        l_bic_cnt  PLS_INTEGER;
        l_rte_cnt  PLS_INTEGER;
    BEGIN
        SELECT SENDER, SWIFT_MSG_TYPE, MEDIA, BRANCH, CCY
          INTO l_sender, l_type, l_media, l_branch, l_ccy
          FROM MSTB_DLY_MSG_IN
         WHERE DCN = p_dcn;

        SELECT COUNT(*)
          INTO l_bic_cnt
          FROM ISTM_BIC_DIRECTORY
         WHERE BIC_CODE = UPPER(TRIM(l_sender))
           AND NVL(RECORD_STAT, 'O') = 'O'
           AND NVL(AUTH_STAT, 'A') = 'A'
           AND NVL(BLACKLISTED, 'N') = 'N';

        IF l_bic_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20061, 'Inbound message sender BIC is unknown, unauthorized, closed or blacklisted.');
        END IF;

        SELECT COUNT(*)
          INTO l_rte_cnt
          FROM MSTB_INCOMING_ROUTING
         WHERE MEDIA = l_media
           AND MSGTYPE = l_type
           AND BRANCH = l_branch
           AND BIC_CODE = UPPER(TRIM(l_sender))
           AND (CURRENCY = l_ccy OR CURRENCY IS NULL)
           AND NVL(AUTH_STAT, 'A') = 'A'
           AND NVL(RECORD_STAT, 'O') = 'O';

        IF l_rte_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20062, 'No authorized incoming route matches media, message type, branch, sender BIC and currency.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Inbound message ' || p_dcn || ' passed lab BIC and routing checks.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20063, 'Inbound message DCN not found: ' || p_dcn);
    END VALIDATE_INBOUND;

    PROCEDURE VALIDATE_OUTBOUND(p_dcn IN VARCHAR2) IS
        l_receiver  MSTB_DLY_MSG_OUT.RECEIVER%TYPE;
        l_type      MSTB_DLY_MSG_OUT.SWIFT_MSG_TYPE%TYPE;
        l_ccy       MSTB_DLY_MSG_OUT.CCY%TYPE;
        l_amount    MSTB_DLY_MSG_OUT.AMOUNT%TYPE;
        l_bic_cnt   PLS_INTEGER;
        l_limit     ISTM_TXNCCY_LIMIT_DETAILS.LIMIT_AMOUNT%TYPE;
        l_type_code ISTM_TXNCCY_LIMIT_MASTER.SWIFT_MSG_TYPE%TYPE;
    BEGIN
        SELECT RECEIVER, SWIFT_MSG_TYPE, CCY, AMOUNT
          INTO l_receiver, l_type, l_ccy, l_amount
          FROM MSTB_DLY_MSG_OUT
         WHERE DCN = p_dcn;

        SELECT COUNT(*)
          INTO l_bic_cnt
          FROM ISTM_BIC_DIRECTORY
         WHERE BIC_CODE = UPPER(TRIM(l_receiver))
           AND NVL(RECORD_STAT, 'O') = 'O'
           AND NVL(AUTH_STAT, 'A') = 'A'
           AND NVL(BLACKLISTED, 'N') = 'N';

        IF l_bic_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20064, 'Outbound receiver BIC is unknown, unauthorized, closed or blacklisted.');
        END IF;

        l_type_code := UPPER(TRIM(l_type));
        IF SUBSTR(l_type_code, 1, 2) = 'MT' THEN
            l_type_code := SUBSTR(l_type_code, 3);
        END IF;

        BEGIN
            SELECT D.LIMIT_AMOUNT
              INTO l_limit
              FROM ISTM_TXNCCY_LIMIT_MASTER M
              JOIN ISTM_TXNCCY_LIMIT_DETAILS D
                ON D.BIC_CODE = M.BIC_CODE
               AND D.SWIFT_MSG_TYPE = M.SWIFT_MSG_TYPE
               AND D.TYPE = M.TYPE
             WHERE M.BIC_CODE = UPPER(TRIM(l_receiver))
               AND M.SWIFT_MSG_TYPE = l_type_code
               AND M.TYPE IN ('O', 'B')
               AND D.CURRENCY_CODE = l_ccy
               AND NVL(M.RECORD_STAT, 'O') = 'O'
               AND NVL(M.AUTH_STAT, 'A') = 'A';
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20065, 'No authorized bilateral limit exists for receiver, message type and currency.');
        END;

        IF l_limit IS NOT NULL AND l_amount > l_limit THEN
            RAISE_APPLICATION_ERROR(-20066, 'Payment amount exceeds bilateral currency limit.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Outbound message ' || p_dcn || ' passed lab BIC and limit checks.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20067, 'Outbound message DCN not found: ' || p_dcn);
    END VALIDATE_OUTBOUND;

    PROCEDURE AUTHORIZE_OUTBOUND(p_dcn IN VARCHAR2, p_checker_id IN VARCHAR2) IS
        l_maker     MSTB_DLY_MSG_OUT.MAKER_ID%TYPE;
        l_auth_stat MSTB_DLY_MSG_OUT.AUTH_STAT%TYPE;
    BEGIN
        SELECT MAKER_ID, AUTH_STAT
          INTO l_maker, l_auth_stat
          FROM MSTB_DLY_MSG_OUT
         WHERE DCN = p_dcn
         FOR UPDATE;

        IF UPPER(TRIM(l_maker)) = UPPER(TRIM(p_checker_id)) THEN
            RAISE_APPLICATION_ERROR(-20068, 'Maker and checker must be different users.');
        END IF;

        IF l_auth_stat = 'A' THEN
            RAISE_APPLICATION_ERROR(-20069, 'Outbound message is already authorized.');
        END IF;

        VALIDATE_OUTBOUND(p_dcn);

        UPDATE MSTB_DLY_MSG_OUT
           SET AUTH_STAT = 'A',
               CHECKER_ID = SUBSTR(p_checker_id, 1, 12),
               CHECKER_DT_STAMP = SYSDATE,
               ONCE_AUTH = 'Y'
         WHERE DCN = p_dcn;

        DBMS_OUTPUT.PUT_LINE('Outbound message ' || p_dcn || ' authorized in the training schema.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20070, 'Outbound message DCN not found: ' || p_dcn);
    END AUTHORIZE_OUTBOUND;

    PROCEDURE MARK_OUTBOUND_HANDOFF(p_dcn IN VARCHAR2, p_actor IN VARCHAR2) IS
        l_auth_stat      MSTB_DLY_MSG_OUT.AUTH_STAT%TYPE;
        l_generate_status MSTB_DLY_MSG_OUT.GENERATE_STATUS%TYPE;
    BEGIN
        SELECT AUTH_STAT, GENERATE_STATUS
          INTO l_auth_stat, l_generate_status
          FROM MSTB_DLY_MSG_OUT
         WHERE DCN = p_dcn
         FOR UPDATE;

        IF l_auth_stat <> 'A' THEN
            RAISE_APPLICATION_ERROR(-20071, 'Authorize the outbound message before simulating handoff.');
        END IF;

        IF l_generate_status <> 'G' THEN
            RAISE_APPLICATION_ERROR(-20072, 'Message is not marked as generated (G); handoff is blocked.');
        END IF;

        UPDATE MSTB_DLY_MSG_OUT
           SET HANDOFF_TIME = SYSDATE,
               NO_OF_HANDOFF = NVL(NO_OF_HANDOFF, 0) + 1,
               PROCESSED_FLAG = 'Y',
               DELIVERY_BY = SUBSTR(p_actor, 1, 20)
         WHERE DCN = p_dcn;

        DBMS_OUTPUT.PUT_LINE('Local handoff simulation recorded for ' || p_dcn || '. No network transmission occurred.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20073, 'Outbound message DCN not found: ' || p_dcn);
    END MARK_OUTBOUND_HANDOFF;

    PROCEDURE RECORD_ACK_NACK(p_dcn IN VARCHAR2, p_ack_nack IN VARCHAR2, p_actor IN VARCHAR2) IS
    BEGIN
        IF UPPER(TRIM(p_ack_nack)) NOT IN ('A', 'N') THEN
            RAISE_APPLICATION_ERROR(-20074, 'Use A for ACK or N for NACK in this training package.');
        END IF;

        UPDATE MSTB_DLY_MSG_OUT
           SET ACK_NACK_STATUS = UPPER(TRIM(p_ack_nack)),
               DELIVERY_BY = NVL(DELIVERY_BY, SUBSTR(p_actor, 1, 20))
         WHERE DCN = p_dcn;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20075, 'Outbound message DCN not found: ' || p_dcn);
        END IF;

        DBMS_OUTPUT.PUT_LINE('Lab ACK/NACK value recorded for ' || p_dcn || '. Confirm release-specific codes before using any real FLEXCUBE database.');
    END RECORD_ACK_NACK;

END FCUBS_SWIFT_LAB_PKG;
/
