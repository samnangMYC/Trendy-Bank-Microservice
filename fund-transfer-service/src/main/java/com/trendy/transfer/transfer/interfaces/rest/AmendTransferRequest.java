package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.AmendTransferCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.LocalDate;

/** All fields of the corrected transfer; one that is left out becomes empty. */
public record AmendTransferRequest(

        @NotBlank
        @Size(max = 3)
        @Schema(example = "001")
        String drAccBrn,

        @NotBlank
        @Size(max = 20)
        @Schema(example = "000000000000010004")
        String drAccount,

        @NotBlank
        @Size(max = 3)
        @Schema(example = "001")
        String crAccBrn,

        @NotBlank
        @Size(max = 20)
        @Schema(example = "000000000000010005")
        String crAccount,

        @NotNull
        @Pattern(regexp = "[A-Z]{3}", message = "must be a 3-letter currency code")
        @Schema(example = "KHR")
        String ccy,

        @NotNull
        @DecimalMin("0.01")
        @Digits(integer = 15, fraction = 2)
        @Schema(example = "50000")
        BigDecimal amount,

        LocalDate valueDate,

        @Size(max = 255)
        String narrative,

        // Must be the maker of the transfer
        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABMAKER")
        String userId,

        // Optional; true after the user has read the warnings of a CONFIRMATION_REQUIRED answer
        Boolean acceptOverrides
) {

    public AmendTransferCommand toCommand(String contractRefNo) {
        return new AmendTransferCommand(contractRefNo, drAccBrn.trim(), drAccount.trim(), crAccBrn.trim(),
                crAccount.trim(), ccy, amount, valueDate, narrative, userId.trim(), Boolean.TRUE.equals(acceptOverrides));
    }
}
