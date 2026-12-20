package com.trendy.customer.customer.application.dto;

import java.util.List;

public record CustomerSearchResult(
        List<CustomerSummary> content,
        int page,
        int size,
        long totalElements,
        int totalPages
) {
}
