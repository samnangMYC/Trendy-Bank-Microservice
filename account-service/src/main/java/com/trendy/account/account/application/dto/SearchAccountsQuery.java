package com.trendy.account.account.application.dto;

/**
 * Criteria for ACC-002. A null criterion is not applied.
 */
public record SearchAccountsQuery(
        String search,
        String customerNo,
        String branchCode,
        String accountClass,
        String currency,
        AccountStatus status,
        int page,
        int size
) {

    public long offset() {
        return (long) page * size;
    }
}
