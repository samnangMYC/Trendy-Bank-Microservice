package com.trendy.customer.customer.application.dto;

/**
 * @param requestRefNo set only if the update waits for authorization
 * @param modNo current version of the customer
 */
public record CustomerUpdateResult(
        String customerNo,
        UpdateStatus status,
        String requestRefNo,
        int modNo
) {
    /** A draft is updated at once; an authorized customer only after another user authorizes it. */
    public enum UpdateStatus {
        APPLIED,
        PENDING_AUTHORIZATION
    }
}
