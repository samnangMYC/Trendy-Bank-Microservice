package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.LocalDate;

/** As InternalTransferRequest, but everything that is not known yet can be left out. */
public record HoldTransferRequest(

        @NotBlank
        @Size(max = 16)
        @Schema(example = "MB2612270002")
        String sourceRef,

        @Size(max = 3)
        @Schema(example = "001")
        String drAccBrn,

        @Size(max = 20)
        @Schema(example = "000000000000010004")
        String drAccount,

        @Size(max = 3)
        String crAccBrn,

        @Size(max = 20)
        String crAccount,

        @Pattern(regexp = "[A-Z]{3}", message = "must be a 3-letter currency code")
        @Schema(example = "KHR")
        String ccy,

        @DecimalMin("0.01")
        @Digits(integer = 15, fraction = 2)
        BigDecimal amount,

        LocalDate valueDate,

        @Size(max = 255)
        String narrative,

        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABMAKER")
        String makerId
) {

    public SubmitTransferCommand toCommand() {
        return new SubmitTransferCommand(sourceRef.trim(), drAccBrn, drAccount, crAccBrn, crAccount,
                ccy, amount, valueDate, narrative, makerId.trim(), false, true);
    }
}
