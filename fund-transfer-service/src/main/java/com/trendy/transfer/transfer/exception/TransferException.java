package com.trendy.transfer.transfer.exception;

public class TransferException extends RuntimeException {

    private final TransferError error;

    public TransferException(TransferError error, String message) {
        super(message);
        this.error = error;
    }

    public TransferError getError() {
        return error;
    }
}
