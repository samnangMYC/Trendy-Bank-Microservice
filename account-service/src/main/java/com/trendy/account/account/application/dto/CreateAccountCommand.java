package com.trendy.account.account.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

public record CreateAccountCommand(
        // Account identification
        String acGlNo,
        String branchCode,
        String currency,
        String customerNo,
        String accountClass,
        String accountDesc,

        // Legacy response metadata (not persisted by this procedure)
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
        String makerId
) {}