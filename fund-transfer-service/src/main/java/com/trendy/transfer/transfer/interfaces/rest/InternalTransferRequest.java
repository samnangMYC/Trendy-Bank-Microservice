package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.LocalDate;

public record InternalTransferRequest(

        // Chosen by the caller; repeating it is refused, so a retry cannot pay twice
        @NotBlank
        @Size(max = 16)
        @Schema(example = "MB2612270001")
        String sourceRef,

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

        // Must be the currency of both accounts
        @NotNull
        @Pattern(regexp = "[A-Z]{3}", message = "must be a 3-letter currency code")
        @Schema(example = "KHR")
        String ccy,

        @NotNull
        @DecimalMin("0.01")
        @Digits(integer = 15, fraction = 2)
        @Schema(example = "50000")
        BigDecimal amount,

        // Optional; only today is accepted
        LocalDate valueDate,

        @Size(max = 255)
        @Schema(example = "Rent December")
        String narrative,

        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABMAKER")
        String makerId

) {

    public SubmitTransferCommand toCommand() {
        return new SubmitTransferCommand(
                sourceRef.trim(), drAccBrn.trim(), drAccount.trim(), crAccBrn.trim(), crAccount.trim(),
                ccy, amount, valueDate, narrative, makerId.trim());
    }
}
