package com.trendy.account.account.application.dto;

import java.math.BigDecimal;

public record AccountClassCurrency(
        String currency,
        BigDecimal minBalance,
        BigDecimal minOpeningBalance,
        BigDecimal openingCharges,
        BigDecimal atmCashLimit,
        BigDecimal atmTransactionLimit
) {}
