package com.trendy.account.account.exception;

public class AccountClassNotFoundException extends RuntimeException {

    public AccountClassNotFoundException() {
        super("Account class not found.");
    }
}
