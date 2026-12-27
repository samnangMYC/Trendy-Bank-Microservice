package com.trendy.account.account.application.dto;

/**
 * @param branchCode optional on input; needed only if several branches use the account number
 * @param offsetAccountNo receives the remaining balance; optional if the balance is zero
 * @param offsetBranchCode optional; defaults to the branch of the account being closed
 */
public record SubmitClosureCommand(
        String accountNo,
        String branchCode,
        String reason,
        String offsetAccountNo,
        String offsetBranchCode,
        String makerId
) {

    public SubmitClosureCommand withBranchCode(String resolvedBranchCode) {
        return new SubmitClosureCommand(
                accountNo, resolvedBranchCode, reason, offsetAccountNo, offsetBranchCode, makerId);
    }
}
