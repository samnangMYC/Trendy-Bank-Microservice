package com.trendy.transfer.transfer.exception;

import java.util.Arrays;
import java.util.List;
import java.util.Optional;

/**
 * Business errors returned by GWPKS_FTSERVICE. Codes missing here (FT-99x and
 * product or GL setup faults) are core banking failures, not something the caller can fix.
 */
public enum TransferError {
    INVALID_REQUEST("FT-001", "FT-002", "FT-027"),
    TRANSFER_NOT_FOUND("FT-019"),
    ACCOUNT_NOT_FOUND("FT-ACC-006", "FT-020"),
    DUPLICATE_SOURCE_REF("FT-017"),
    NOT_AWAITING_AUTHORIZATION("FT-024"),
    SAME_ACCOUNT("FT-003"),
    CURRENCY_MISMATCH("FT-006"),
    CURRENCY_NOT_SUPPORTED("FT-029"),
    DIFFERENT_BRANCHES("FT-021"),
    BELOW_MINIMUM_AMOUNT("FT-014"),
    ABOVE_MAXIMUM_AMOUNT("FT-015"),
    DAILY_LIMIT_EXCEEDED("FT-016"),
    INSUFFICIENT_BALANCE("FT-022"),
    INVALID_VALUE_DATE("FT-023"),
    VALUE_DATE_PASSED("FT-028"),
    MAKER_CANNOT_DECIDE("FT-025"),
    USER_NOT_ACTIVE("FT-026"),
    ACCOUNT_NOT_OPEN("FT-ACC-001"),
    CUSTOMER_NOT_OPEN("FT-CIF-001"),
    ACCOUNT_RESTRICTED("FT-ACC-002"),
    DEBIT_NOT_ALLOWED("FT-ACC-003"),
    CREDIT_NOT_ALLOWED("FT-ACC-004"),
    ACCOUNT_BUSY("FT-033"),
    CHANNEL_NOT_AVAILABLE("FT-034"),
    BRANCH_NOT_ALLOWED("FT-035"),
    PRODUCT_NOT_ALLOWED("FT-036"),
    USER_LIMIT_EXCEEDED("FT-037"),
    SIMILAR_TRANSFER("FT-038"),
    /** Not a refusal: repeat the request with acceptOverrides after the user has read the message */
    CONFIRMATION_REQUIRED("FT-039"),
    BRANCH_CLOSED("FT-040"),
    VALUE_DATE_IS_HOLIDAY("FT-041"),
    REKEY_MISMATCH("FT-042"),
    NOT_CHANGEABLE("FT-043"),
    NOT_THE_MAKER("FT-044"),
    REVERSAL_NOT_POSSIBLE("FT-030", "FT-045"),
    REVERSAL_WITHOUT_MONEY("FT-031"),
    ALREADY_APPROVED_BY_USER("FT-046");

    private final List<String> codes;

    TransferError(String... codes) {
        this.codes = List.of(codes);
    }

    public static Optional<TransferError> fromCode(String code) {
        return Arrays.stream(values())
                .filter(error -> error.codes.contains(code))
                .findFirst();
    }
}
