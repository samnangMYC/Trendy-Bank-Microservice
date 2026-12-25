package com.trendy.account.account.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

public record AccountCreationResult(

        // Account identification
        String accountNo,
        String customerNo,
        String branchCode,
        String accountClass,
        String currency,
        String accountDesc,
        String customerName,

        // Account configuration
        String jointAcIndicator,
        LocalDate acOpenDate,
        Integer acStmtDay,
        String acStmtCycle,
        String acStmtType,

        // Account facilities
        String chequeBookFacility,
        String atmFacility,
        String passbookFacility,

        // Account limits
        BigDecimal offlineLimit,
        BigDecimal minReqdBal,

        // Additional configuration
        String accountType,
        String media,
        String makerId,

        // Account status
        String status

) {}