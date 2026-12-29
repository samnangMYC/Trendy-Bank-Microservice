-- Users. Shared by every package that receives a maker or a checker.
CREATE OR REPLACE PACKAGE SMPKS_USER AUTHID DEFINER AS

    -- TRUE if the user exists, is authorized and active, and is inside its validity dates.
    -- The caller reports the error in its own way.
    FUNCTION FN_IS_ACTIVE(P_USER_ID IN VARCHAR2) RETURN BOOLEAN;

END SMPKS_USER;
/
CREATE OR REPLACE PACKAGE BODY SMPKS_USER AS

    FUNCTION FN_IS_ACTIVE(P_USER_ID IN VARCHAR2) RETURN BOOLEAN IS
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
        RETURN L_COUNT > 0;
    END FN_IS_ACTIVE;

END SMPKS_USER;
/
