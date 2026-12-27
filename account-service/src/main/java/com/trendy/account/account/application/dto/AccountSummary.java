package com.trendy.account.account.application.dto;

import java.time.LocalDate;

public record AccountSummary(
        String accountNo,
        String customerNo,
        String customerName,
        String branchCode,
        String branchName,
        String accountClass,
        String accountClassDesc,
        String currency,
        String accountDesc,
        String accountType,
        String jointAcIndicator,
        LocalDate acOpenDate,
        AccountStatus status
) {}
