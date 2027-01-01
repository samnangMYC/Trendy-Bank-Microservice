package com.trendy.transfer.transfer.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * An accounting entry of a transfer.
 *
 * @param accountNo  a customer account, or a general ledger account if gl is true
 * @param drCr       D or C
 * @param lcyAmount  amount in local currency
 */
public record TransferEntry(
        int eventSeqNo,
        int entrySeqNo,
        String eventCode,
        String branchCode,
        String accountNo,
        boolean gl,
        String drCr,
        String amountTag,
        String trnCode,
        String ccy,
        BigDecimal amount,
        BigDecimal lcyAmount,
        LocalDate bookDate,
        LocalDate valueDate
) { }
