package com.trendy.account.account.exception;

public class AccountServicingException extends RuntimeException {

    private final AccountServicingError error;

    public AccountServicingException(AccountServicingError error, String message) {
        super(message);
        this.error = error;
    }

    public AccountServicingError getError() {
        return error;
    }
}
