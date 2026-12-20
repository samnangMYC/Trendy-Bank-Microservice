package com.trendy.customer.customer.application.dto;

public record SearchCustomersQuery(
        String search,
        String customerType,
        String customerCategory,
        String localBranch,
        int page,
        int size
) {
}
