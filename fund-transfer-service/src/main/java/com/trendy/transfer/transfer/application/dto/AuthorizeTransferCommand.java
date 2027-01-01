package com.trendy.transfer.transfer.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * @param acceptOverrides the checker has read and confirmed the warnings
 * @param amount          this and the next fields: what the checker typed again, where the product asks for it
 */
public record AuthorizeTransferCommand(
        String contractRefNo,
        String checkerId,
        boolean acceptOverrides,
        BigDecimal amount,
        LocalDate valueDate,
        String drAccount,
        String crAccount
) { }
