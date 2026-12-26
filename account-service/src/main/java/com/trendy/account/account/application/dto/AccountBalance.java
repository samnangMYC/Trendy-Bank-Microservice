package com.trendy.account.account.application.dto;

import java.math.BigDecimal;

/**
 * Balances in the account currency.
 */
public record AccountBalance(
        String accountNo,
        String branchCode,
        String customerNo,
        String currency,
        BigDecimal openingBalance,
        BigDecimal currentBalance,
        BigDecimal availableBalance,
        BigDecimal blockedAmount,
        BigDecimal uncollectedAmount,
        BigDecimal unauthorizedDebit,
        BigDecimal unauthorizedCredit,
        BigDecimal todayDebitTurnover,
        BigDecimal todayCreditTurnover,
        BigDecimal minRequiredBalance,
        AccountStatus status
) {}
