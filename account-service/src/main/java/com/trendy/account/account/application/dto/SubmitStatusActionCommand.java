package com.trendy.account.account.application.dto;

/** @param branchCode optional on input; needed only if several branches use the account number */
public record SubmitStatusActionCommand(
        String accountNo,
        String branchCode,
        AccountStatusAction action,
        String reason,
        String makerId
) {

    public SubmitStatusActionCommand withBranchCode(String resolvedBranchCode) {
        return new SubmitStatusActionCommand(accountNo, resolvedBranchCode, action, reason, makerId);
    }
}
