package com.trendy.transfer.transfer.application.dto;

/** FTTB_CONTRACT_MASTER.PROCESS_STATUS. CAPTURED waits for another user's authorization. */
public enum TransferStatus {
    CAPTURED,
    AUTHORIZED,
    PROCESSED,
    REJECTED,
    REVERSED
}
