package com.trendy.account.account.exception;

/**
 * The account number exists in several branches and no branch was given.
 */
public class AmbiguousAccountException extends RuntimeException {

    public AmbiguousAccountException() {
        super("Account number exists in more than one branch. Specify branchCode.");
    }
}
