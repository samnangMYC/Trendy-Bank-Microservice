package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.AuthorizeTransferCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.LocalDate;

public record AuthorizeRequest(

        // Must differ from the maker
        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABCHECKER")
        String checkerId,

        // Optional; true after the checker has read the openWarnings of the transfer
        Boolean acceptOverrides,

        // The next four: what the checker types again. Needed only if rekeyFields of the transfer names them
        @Schema(example = "50000")
        BigDecimal amount,

        LocalDate valueDate,

        @Size(max = 20)
        String drAccount,

        @Size(max = 20)
        String crAccount
) {

    public AuthorizeTransferCommand toCommand(String contractRefNo) {
        return new AuthorizeTransferCommand(contractRefNo, checkerId.trim(), Boolean.TRUE.equals(acceptOverrides),
                amount, valueDate, drAccount, crAccount);
    }
}
