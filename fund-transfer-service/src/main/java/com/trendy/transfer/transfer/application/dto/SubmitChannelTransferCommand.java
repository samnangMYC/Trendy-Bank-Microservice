package com.trendy.transfer.transfer.application.dto;

import java.math.BigDecimal;

/**
 * A transfer that a customer enters in a channel.
 *
 * @param channel    source code of the channel, such as MOBILE
 * @param customerNo the customer that the channel has identified; owner of the debit account
 * @param sourceRef  idempotency key within the channel
 */
public record SubmitChannelTransferCommand(
        String channel,
        String customerNo,
        String sourceRef,
        String drAccBrn,
        String drAccount,
        String crAccBrn,
        String crAccount,
        String ccy,
        BigDecimal amount,
        String narrative
) { }
