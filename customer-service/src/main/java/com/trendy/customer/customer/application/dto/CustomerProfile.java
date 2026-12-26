package com.trendy.customer.customer.application.dto;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

/**
 * Consolidated view of a customer (CUS-005). Accounts belong to account-service.
 *
 * @param kyc null if no KYC details are recorded
 * @param pendingRequest null if nothing waits for authorization
 */
public record CustomerProfile(
        CustomerSummary customer,
        RecordStatus status,
        KycInformation kyc,
        List<Relationship> relationships,
        PendingRequest pendingRequest
) {
    /** @param modNo version to send with an update */
    public record RecordStatus(
            CustomerStatus status,
            boolean frozen,
            boolean deceased,
            boolean whereaboutsUnknown,
            int modNo,
            String makerId,
            LocalDateTime makerDate,
            String checkerId,
            LocalDateTime checkerDate
    ) { }

    public record KycInformation(
            String accountPurpose,
            String comments,
            LocalDate nextReviewDate,
            boolean authorized
    ) { }

    public record Relationship(
            String relatedCustomerNo,
            String relatedCustomerName,
            String relationship,
            LocalDate effectiveDate,
            LocalDate expiryDate
    ) { }

    /** @param action UPDATE, DEACTIVATE or REACTIVATE */
    public record PendingRequest(
            String requestRefNo,
            String action,
            String reason,
            String makerId,
            LocalDateTime requestedAt
    ) { }
}
