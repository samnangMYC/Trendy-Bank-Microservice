package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.SubmitChannelTransferCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;

public record ChannelTransferRequest(

        // A channel that is set up in FTTM_SOURCE
        @NotBlank
        @Size(max = 12)
        @Schema(example = "MOBILE")
        String channel,

        // The customer that the channel has logged in; the debit account must be theirs
        @NotBlank
        @Size(max = 9)
        String customerNo,

        // Chosen by the channel. A retry with the same values returns the first transfer, so it cannot pay twice
        @NotBlank
        @Size(max = 16)
        @Schema(example = "MB2612310001")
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

        @Size(max = 255)
        @Schema(example = "Lunch")
        String narrative

) {

    public SubmitChannelTransferCommand toCommand() {
        return new SubmitChannelTransferCommand(
                channel.trim(), customerNo.trim(), sourceRef.trim(), drAccBrn.trim(), drAccount.trim(),
                crAccBrn.trim(), crAccount.trim(), ccy, amount, narrative);
    }
}
