package com.trendy.account.account.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

public record AccountDetails(

        // Account identification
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
        String altAccountNo,
        String iban,

        // Account configuration
        String jointAcIndicator,
        LocalDate acOpenDate,
        Integer acStmtDay,
        String acStmtCycle,
        String acStmtType,
        String media,

        // Account facilities
        String chequeBookFacility,
        String atmFacility,
        String passbookFacility,

        // Account limits
        BigDecimal offlineLimit,
        BigDecimal minReqdBal,

        // Restrictions, Y or N. Several can apply at once; status shows only one.
        String noDebit,
        String noCredit,
        String stopPayment,
        String blocked,
        String frozen,
        String dormant,
        LocalDate dormancyDate,

        // Audit
        String makerId,
        String checkerId,

        // Account status
        AccountStatus status
) {}
