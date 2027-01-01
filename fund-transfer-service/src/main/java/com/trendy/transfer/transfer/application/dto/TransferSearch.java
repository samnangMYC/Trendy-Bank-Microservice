package com.trendy.transfer.transfer.application.dto;

/** A null field is not used. The oldest transfers come first. */
public record TransferSearch(
        TransferStatus status,
        String branchCode,
        String reversalStatus,
        int page,
        int size
) { }
