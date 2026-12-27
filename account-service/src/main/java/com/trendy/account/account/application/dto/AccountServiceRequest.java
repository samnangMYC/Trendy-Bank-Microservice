package com.trendy.account.account.application.dto;

/**
 * A stored request. The account changes only after another user authorizes it.
 */
public record AccountServiceRequest(
        String requestRefNo,
        String accountNo,
        String branchCode,
        String action,
        String requestStatus
) {

    public static AccountServiceRequest pending(
            String requestRefNo, String accountNo, String branchCode, String action) {

        return new AccountServiceRequest(
                requestRefNo, accountNo, branchCode, action, "PENDING_AUTHORIZATION");
    }
}
