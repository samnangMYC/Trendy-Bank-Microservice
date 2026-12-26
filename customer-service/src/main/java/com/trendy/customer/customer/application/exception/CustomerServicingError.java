package com.trendy.customer.customer.application.exception;

/** Reasons why a customer operation is refused. The names are part of the API's error body. */
public enum CustomerServicingError {
    INVALID_REQUEST,
    CUSTOMER_NOT_FOUND,
    CUSTOMER_INACTIVE,
    CUSTOMER_NOT_AUTHORIZED,
    REQUEST_ALREADY_PENDING,
    CUSTOMER_CHANGED,
    NOTHING_TO_CHANGE,
    OPEN_ACCOUNTS_EXIST,
    CUSTOMER_ALREADY_ACTIVE,
    USER_NOT_ACTIVE,
    CUSTOMER_DECEASED
}
