package com.trendy.transfer.transfer.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * Replaces all fields of a transfer that is not authorized.
 *
 * @param userId          must be the maker of the transfer
 * @param acceptOverrides the user has read and confirmed the warnings
 */
public record AmendTransferCommand(
        String contractRefNo,
        String drAccBrn,
        String drAccount,
        String crAccBrn,
        String crAccount,
        String ccy,
        BigDecimal amount,
        LocalDate valueDate,
        String narrative,
        String userId,
        boolean acceptOverrides
) { }
