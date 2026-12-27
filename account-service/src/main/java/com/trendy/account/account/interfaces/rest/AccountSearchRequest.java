package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountStatus;
import com.trendy.account.account.application.dto.SearchAccountsQuery;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.util.Locale;

/**
 * Query parameters for ACC-002. Every filter is optional.
 */
public record AccountSearchRequest(

        // Partial match on account number, description, customer number or name
        @Size(max = 100)
        String search,

        @Pattern(
                regexp = "\\s*|[0-9]{1,9}",
                message = "Customer number must contain 1 to 9 digits"
        )
        String customerNo,

        @Size(max = 3)
        String branchCode,

        @Size(max = 6)
        String accountClass,

        @Pattern(
                regexp = "\\s*|[A-Za-z]{3}",
                message = "Currency must be a 3-letter code"
        )
        String currency,

        AccountStatus status,

        @Min(0)
        Integer page,

        @Min(1)
        @Max(100)
        Integer size

) {

    private static final int DEFAULT_PAGE = 0;
    private static final int DEFAULT_SIZE = 20;

    public SearchAccountsQuery toQuery() {

        return new SearchAccountsQuery(
                normalize(search),
                normalize(customerNo),
                normalize(branchCode),
                normalize(accountClass),
                normalize(currency),
                status,
                page == null ? DEFAULT_PAGE : page,
                size == null ? DEFAULT_SIZE : size
        );
    }

    private static String normalize(String value) {
        return value == null || value.isBlank()
                ? null
                : value.trim().toUpperCase(Locale.ROOT);
    }
}
