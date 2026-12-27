package com.trendy.transfer.transfer.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * @param sourceRef idempotency key; a second transfer with the same value is refused
 * @param valueDate optional; only today is accepted
 */
public record SubmitTransferCommand(
        String sourceRef,
        String drAccBrn,
        String drAccount,
        String crAccBrn,
        String crAccount,
        String ccy,
        BigDecimal amount,
        LocalDate valueDate,
        String narrative,
        String makerId
) { }
