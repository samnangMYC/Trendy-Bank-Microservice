package com.trendy.transfer.transfer.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * @param sourceRef idempotency key; repeating the same request returns the first transfer, another
 *                  request with the same value is refused
 * @param valueDate optional; whether a day other than today is accepted depends on the product
 * @param acceptOverrides the maker has read and confirmed the warnings
 * @param hold      save it on hold; then only sourceRef and makerId are needed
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
        String makerId,
        boolean acceptOverrides,
        boolean hold
) { }
