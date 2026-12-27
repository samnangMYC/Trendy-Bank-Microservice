package com.trendy.account.account.exception;

public class CoreBankingBusinessException extends RuntimeException {

    private final String errorCode;

    public CoreBankingBusinessException(String errorCode, String message) {
        super(message);
        this.errorCode = errorCode;
    }

    public String getErrorCode() {
        return errorCode;
    }
}