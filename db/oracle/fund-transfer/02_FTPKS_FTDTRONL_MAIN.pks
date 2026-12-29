-- FTDTRONL (FT Contract Online). The names follow FLEXCUBE; the code is this project's own.
-- Do not install these packages in a schema that holds a real FLEXCUBE.
CREATE OR REPLACE PACKAGE FTPKS_FTDTRONL_MAIN AS

    TYPE TY_FTDTRONL IS RECORD(
        FUNCTION_ID       VARCHAR2(8),
        ACTION_CODE       VARCHAR2(12),
        PRODUCT_CODE      VARCHAR2(4),
        SOURCE_CODE       VARCHAR2(20),
        SOURCE_REF        VARCHAR2(30),
        CONTRACT_REF_NO   VARCHAR2(30),
        USER_REF_NO       VARCHAR2(30),
        BRANCH_CODE       VARCHAR2(3),
        CUSTOMER          VARCHAR2(20),
        FT_TYPE           VARCHAR2(1),
        DR_ACC_BRN        VARCHAR2(3),
        DR_ACCOUNT        VARCHAR2(20),
        CR_ACC_BRN        VARCHAR2(3),
        CR_ACCOUNT        VARCHAR2(20),
        DR_CCY            VARCHAR2(3),
        CR_CCY            VARCHAR2(3),
        DR_AMOUNT         NUMBER(22,3),
        CR_AMOUNT         NUMBER(22,3),
        EXCH_RATE         NUMBER(22,10),
        BOOK_DATE         DATE,
        VALUE_DATE        DATE,
        NARRATIVE         VARCHAR2(255),
        MAKER_ID          VARCHAR2(30),
        CHECKER_ID        VARCHAR2(30),
        PROCESS_STATUS    VARCHAR2(10),
        AUTH_STAT         VARCHAR2(1)
    );

    C_FUNCTION_ID CONSTANT VARCHAR2(8)  := 'FTDTRONL';

    C_NEW         CONSTANT VARCHAR2(12) := 'NEW';           -- Enter, unauthorized
    C_AUTH        CONSTANT VARCHAR2(12) := 'AUTH';          -- Authorize and post
    C_DELETE      CONSTANT VARCHAR2(12) := 'DELETE';        -- Reject an unauthorized contract
    C_REVERSE     CONSTANT VARCHAR2(12) := 'REVERSE';       -- Reverse a posted contract
    C_QUERY       CONSTANT VARCHAR2(12) := 'EXECUTEQUERY';

    -- Runs one action through its stages, each with its KERNEL and CUSTOM hooks.
    --   NEW:     fill the contract fields and MAKER_ID.
    --   Others:  fill CONTRACT_REF_NO and, except for a query, CHECKER_ID (the acting user).
    --            A SOURCE_CODE limits the action to contracts of that source.
    -- Returns FALSE with an error code and text, and then nothing was changed.
    -- The caller commits.
    FUNCTION FN_MAIN(
        P_ACTION_CODE IN VARCHAR2,
        P_FTDTRONL    IN OUT NOCOPY TY_FTDTRONL,
        P_ERR_CODE    OUT VARCHAR2,
        P_ERR_PARAMS  OUT VARCHAR2
    ) RETURN BOOLEAN;

END FTPKS_FTDTRONL_MAIN;
/
