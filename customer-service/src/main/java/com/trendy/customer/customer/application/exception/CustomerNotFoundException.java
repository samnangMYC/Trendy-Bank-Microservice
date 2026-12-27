package com.trendy.customer.customer.application.exception;

public class CustomerNotFoundException extends CustomerServicingException {

    public CustomerNotFoundException() {
        super(CustomerServicingError.CUSTOMER_NOT_FOUND, "Customer not found.");
    }
}
