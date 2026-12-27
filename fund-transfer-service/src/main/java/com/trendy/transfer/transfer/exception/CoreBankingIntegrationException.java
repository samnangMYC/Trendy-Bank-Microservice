package com.trendy.transfer.transfer.exception;

public class CoreBankingIntegrationException extends RuntimeException {

    public CoreBankingIntegrationException(String message) {
        super(message);
    }

    public CoreBankingIntegrationException(String message, Throwable cause) {
        super(message, cause);
    }
}
