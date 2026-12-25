package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.CreateAccountCommand;
import jakarta.validation.constraints.*;

import java.math.BigDecimal;
import java.time.LocalDate;

public record AccountRequest(

        // Account identification
        @NotBlank
        @Pattern(
                regexp = "[0-9]{1,9}",
                message = "Customer number must contain 1 to 9 digits"
        )
        String customerNo,

        @NotBlank
        @Size(max = 20)
        String branchCode,

        @NotBlank
        @Size(max = 20)
        String accountClass,

        @NotBlank
        @Pattern(
                regexp = "[A-Z]{3}",
                message = "Currency must be a 3-letter uppercase code"
        )
        String currency,

        @NotBlank
        @Size(max = 100)
        String accountDesc,

        @NotBlank
        @Size(max = 20)
        String acGlNo,

        @Size(max = 100)
        String customerName,

        // Account configuration
        @Pattern(regexp = "[SJT]", message = "Invalid joint account indicator")
        String jointAcIndicator,

        LocalDate acOpenDate,

        @Min(1)
        @Max(31)
        Integer acStmtDay,

        String acStmtCycle,

        String acStmtType,

        // Account facilities
        @Pattern(regexp = "[YN]")
        String chequeBookFacility,

        @Pattern(regexp = "[YN]")
        String atmFacility,

        @Pattern(regexp = "[YN]")
        String passbookFacility,

        // Account limits
        @DecimalMin("0.0")
        BigDecimal offlineLimit,

        @DecimalMin("0.0")
        BigDecimal minReqdBal,

        // Additional configuration
        String accountType,

        String media,

        @Size(max = 50)
        String makerId

) {

    public CreateAccountCommand toCommand() {

        return new CreateAccountCommand(
                safeTrim(acGlNo),
                safeTrim(branchCode),
                safeTrim(currency),
                safeTrim(customerNo),
                safeTrim(accountClass),
                safeTrim(accountDesc),
                safeTrim(customerName),

                safeTrim(jointAcIndicator),
                acOpenDate,
                acStmtDay,
                safeTrim(acStmtCycle),
                safeTrim(acStmtType),

                safeTrim(chequeBookFacility),
                safeTrim(atmFacility),
                safeTrim(passbookFacility),

                offlineLimit,
                minReqdBal,

                safeTrim(accountType),
                safeTrim(media),
                safeTrim(makerId)
        );
    }

    private static String safeTrim(String value) {
        return value == null ? null : value.trim();
    }
}