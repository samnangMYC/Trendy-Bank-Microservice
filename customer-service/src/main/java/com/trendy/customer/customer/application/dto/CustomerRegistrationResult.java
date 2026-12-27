package com.trendy.customer.customer.application.dto;

public record CustomerRegistrationResult(
        String customerNo,
        String status,
        String message
) { }
