-- FTDTRONL (FT Contract Online). The names follow FLEXCUBE; the code is this project's own.
-- Do not install these packages in a schema that holds a real FLEXCUBE.
CREATE OR REPLACE PACKAGE FTPKS_FTDTRONL_MAIN AS

    -- One charge of the contract, with the tax on it. The debit account pays both.
    TYPE TY_CHARGE IS RECORD(
        CHARGE_CODE       VARCHAR2(4),
        CHARGE_AMOUNT     NUMBER(22,3),
        INCOME_GL         VARCHAR2(20),
        TAX_CODE          VARCHAR2(10),
        TAX_AMOUNT        NUMBER(22,3),
        TAX_GL            VARCHAR2(20)
    );
    TYPE TY_CHARGES IS TABLE OF TY_CHARGE;

    -- A warning that people may confirm.
    TYPE TY_OVERRIDE IS RECORD(
        ERR_CODE          VARCHAR2(10),
        TEXT              VARCHAR2(255 CHAR)
    );
    TYPE TY_OVERRIDES IS TABLE OF TY_OVERRIDE;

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
        DR_AMOUNT         NUMBER,          -- Not rounded, so that too many decimals can be refused
        CR_AMOUNT         NUMBER,
        EXCH_RATE         NUMBER(22,10),
        BOOK_DATE         DATE,
        VALUE_DATE        DATE,
        NARRATIVE         VARCHAR2(255 CHAR),
        MAKER_ID          VARCHAR2(30),
        CHECKER_ID        VARCHAR2(30),
        PROCESS_STATUS    VARCHAR2(20),
        VERSION_NO        NUMBER(4),
        AUTH_STAT         VARCHAR2(1),
        CHARGE_AMOUNT     NUMBER(22,3),    -- All charges and taxes, on top of DR_AMOUNT
        CHARGES           TY_CHARGES,
        OVERRIDES         TY_OVERRIDES,    -- Raised by this action
        -- Only in the request
        ACCEPT_OVERRIDES  VARCHAR2(1),     -- Y: the acting user has seen the warnings and confirms them
        KEEP_CHARGES      VARCHAR2(1),     -- REVERSE: Y returns the amount but not the charges
        REMARKS           VARCHAR2(500 CHAR), -- AUTH, REJECT
        REKEY_AMOUNT      NUMBER,          -- AUTH: the fields that REKEY_FIELDS of the product names
        REKEY_VALUE_DATE  DATE,
        REKEY_DR_ACCOUNT  VARCHAR2(20),
        REKEY_CR_ACCOUNT  VARCHAR2(20)
    );

    -- PROCESS_STATUS, and the actions that can follow:
    --   HOLD               Not complete, nothing processes it        AMEND, DELETE
    --   CAPTURED           Waits for the checker, the money is held  AUTH, REJECT, AMEND, DELETE
    --   REJECTED           Returned to the maker, nothing is held    AMEND, DELETE
    --   CANCELLED          Final
    --   AUTHORIZED         Only while AUTH runs
    --   PENDING_RELEASE    Approved, waits for its value date        RELEASE, REJECT
    --   FUNDING_EXCEPTION  Approved, but the money is not there      AUTH (try again), REJECT
    --   PROCESSED          Posted                                    REVERSE
    --   REVERSED           Final

    C_FUNCTION_ID CONSTANT VARCHAR2(8)  := 'FTDTRONL';

    C_NEW         CONSTANT VARCHAR2(12) := 'NEW';           -- Enter, unauthorized
    C_HOLD        CONSTANT VARCHAR2(12) := 'HOLD';          -- Save without checks, may be incomplete
    C_AMEND       CONSTANT VARCHAR2(12) := 'AMEND';         -- The maker corrects or completes it: a new version
    C_DELETE      CONSTANT VARCHAR2(12) := 'DELETE';        -- The maker withdraws it, final
    C_AUTH        CONSTANT VARCHAR2(12) := 'AUTH';          -- Approve one level; the last one posts
    C_REJECT      CONSTANT VARCHAR2(12) := 'REJECT';        -- The checker returns or, once approved, cancels it
    C_RELEASE     CONSTANT VARCHAR2(12) := 'RELEASE';       -- Post it on its value date
    C_REVERSE     CONSTANT VARCHAR2(12) := 'REVERSE';       -- Reverse a posted contract
    C_QUERY       CONSTANT VARCHAR2(12) := 'EXECUTEQUERY';

    -- Runs one action through its stages, each with its KERNEL and CUSTOM hooks.
    --   NEW, HOLD: fill the contract fields and MAKER_ID.
    --   AMEND:     fill CONTRACT_REF_NO, all contract fields and CHECKER_ID (the acting user).
    --   Others:    fill CONTRACT_REF_NO and, except for a query, CHECKER_ID (the acting user).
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
