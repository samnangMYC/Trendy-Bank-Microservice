package com.trendy.transfer.transfer.application.dto;

/** FTTB_CONTRACT_MASTER.PROCESS_STATUS. */
public enum TransferStatus {
    /** Saved, perhaps not complete; holds no money */
    HOLD,
    /** Waits for a checker; the amount is held */
    CAPTURED,
    /** Returned to the maker, who can correct or delete it */
    REJECTED,
    /** Given up by the maker, or stopped by a checker after the approval */
    CANCELLED,
    AUTHORIZED,
    /** Approved, waits for its value date */
    PENDING_RELEASE,
    /** Approved, but the debit account has not enough money */
    FUNDING_EXCEPTION,
    PROCESSED,
    REVERSED
}
