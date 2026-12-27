package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.CreateAccountCommand;
import io.swagger.v3.oas.annotations.media.Schema;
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
        @Schema(example = "000000101")
        String customerNo,

        @NotBlank
        @Size(max = 20)
        @Schema(example = "001")
        String branchCode,

        @NotBlank
        @Size(max = 20)
        @Schema(example = "CIRD01")
        String accountClass,

        @NotBlank
        @Pattern(
                regexp = "[A-Z]{3}",
                message = "Currency must be a 3-letter uppercase code"
        )
        @Schema(example = "KHR")
        String currency,

        @NotBlank
        @Size(max = 100)
        @Schema(example = "DARA SOK - INSTANT KHR")
        String accountDesc,

        @NotBlank
        @Size(max = 20)
        @Schema(example = "000000000000019999")
        String acGlNo,

        @Size(max = 100)
        @Schema(example = "DARA SOK")
        String customerName,

        // Account configuration
        @Pattern(regexp = "[SJT]", message = "Invalid joint account indicator")
        @Schema(example = "S")
        String jointAcIndicator,

        LocalDate acOpenDate,

        @Min(1)
        @Max(31)
        @Schema(example = "1")
        Integer acStmtDay,

        @Schema(example = "M")
        String acStmtCycle,

        @Schema(example = "S")
        String acStmtType,

        // Account facilities
        @Pattern(regexp = "[YN]")
        @Schema(example = "N")
        String chequeBookFacility,

        @Pattern(regexp = "[YN]")
        @Schema(example = "N")
        String atmFacility,

        @Pattern(regexp = "[YN]")
        @Schema(example = "N")
        String passbookFacility,

        // Account limits
        @DecimalMin("0.0")
        @Schema(example = "0")
        BigDecimal offlineLimit,

        @DecimalMin("0.0")
        @Schema(example = "0")
        BigDecimal minReqdBal,

        // Additional configuration
        @Schema(example = "S")
        String accountType,

        @Schema(example = "MOBILE")
        String media,

        @Size(max = 50)
        @Schema(example = "LABMAKER")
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