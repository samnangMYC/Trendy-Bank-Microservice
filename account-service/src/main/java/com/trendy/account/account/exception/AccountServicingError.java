package com.trendy.account.account.exception;

import java.util.Arrays;
import java.util.Optional;

/**
 * Business errors raised by PKG_ACCOUNT_SERVICING when a request is submitted.
 */
public enum AccountServicingError {
    INVALID_REQUEST(20101),
    ACCOUNT_NOT_FOUND(20102),
    ACCOUNT_CLOSED(20103),
    ACCOUNT_NOT_AUTHORIZED(20104),
    UNSUPPORTED_ACTION(20105),
    STATUS_ALREADY_SET(20106),
    RESTRICTION_HELD(20107),
    ACCOUNT_FROZEN_OR_BLOCKED(20108),
    ACCOUNT_OVERDRAWN(20109),
    UNCLEARED_AMOUNTS(20110),
    REQUEST_ALREADY_PENDING(20111),
    USER_NOT_ACTIVE(20112),
    INVALID_OFFSET_ACCOUNT(20114),
    INTEREST_PENDING(20115);

    private final int oracleCode;

    AccountServicingError(int oracleCode) {
        this.oracleCode = oracleCode;
    }

    public static Optional<AccountServicingError> fromOracleCode(int code) {
        return Arrays.stream(values())
                .filter(error -> error.oracleCode == code)
                .findFirst();
    }
}
