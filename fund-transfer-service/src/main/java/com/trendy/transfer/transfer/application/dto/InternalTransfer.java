package com.trendy.transfer.transfer.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * @param sourceCode   where it was entered: FT_INTERNAL for a branch, or the channel
 * @param chargeAmount fees and taxes that the debit account pays on top of the amount
 * @param versionNo    1, and one more for each amendment
 * @param rekeyFields  what the checker has to type again, such as AMOUNT,CR_ACCOUNT; null for nothing
 * @param openWarnings what the checker has to confirm; null for nothing
 * @param reversalStatus REQUESTED, REJECTED or COMPLETED; null if nobody asked for a reversal
 */
public record InternalTransfer(
        String contractRefNo,
        String sourceCode,
        String sourceRef,
        String productCode,
        String drAccBrn,
        String drAccount,
        String drAccountDesc,
        String crAccBrn,
        String crAccount,
        String crAccountDesc,
        String ccy,
        BigDecimal amount,
        BigDecimal chargeAmount,
        LocalDate bookDate,
        LocalDate valueDate,
        String narrative,
        TransferStatus processStatus,
        String authStat,
        String makerId,
        LocalDateTime makerDtStamp,
        String checkerId,
        LocalDateTime checkerDtStamp,
        String checkerRemarks,
        String branchCode,
        int versionNo,
        int approvalsDone,
        int approvalsRequired,
        String rekeyFields,
        String openWarnings,
        String reversalStatus,
        String reversalReason,
        String reversalMakerId
) { }
