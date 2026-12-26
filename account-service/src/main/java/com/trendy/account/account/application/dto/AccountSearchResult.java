package com.trendy.account.account.application.dto;

import java.util.List;

public record AccountSearchResult(
        List<AccountSummary> content,
        int page,
        int size,
        long totalElements,
        int totalPages
) {

    public static AccountSearchResult of(
            List<AccountSummary> content, SearchAccountsQuery query, long totalElements) {

        return new AccountSearchResult(
                content,
                query.page(),
                query.size(),
                totalElements,
                (int) Math.ceilDiv(totalElements, query.size())
        );
    }
}
