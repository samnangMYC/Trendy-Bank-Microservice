package com.trendy.customer.customer.application.exception;

public class CustomerServicingException extends RuntimeException {

    private final CustomerServicingError error;

    public CustomerServicingException(CustomerServicingError error, String message) {
        super(message);
        this.error = error;
    }

    public CustomerServicingError getError() {
        return error;
    }
}
