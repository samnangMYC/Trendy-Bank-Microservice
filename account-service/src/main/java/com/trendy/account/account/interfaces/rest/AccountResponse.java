package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountCreationResult;

import java.math.BigDecimal;
import java.time.LocalDate;

public record AccountResponse(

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

) {

    public static AccountResponse from(AccountCreationResult result) {

        return new AccountResponse(
                result.accountNo(),
                result.customerNo(),
                result.branchCode(),
                result.accountClass(),
                result.currency(),
                result.accountDesc(),
                result.customerName(),

                result.jointAcIndicator(),
                result.acOpenDate(),
                result.acStmtDay(),
                result.acStmtCycle(),
                result.acStmtType(),

                result.chequeBookFacility(),
                result.atmFacility(),
                result.passbookFacility(),

                result.offlineLimit(),
                result.minReqdBal(),

                result.accountType(),
                result.media(),
                result.makerId(),

                result.status()
        );
    }
}