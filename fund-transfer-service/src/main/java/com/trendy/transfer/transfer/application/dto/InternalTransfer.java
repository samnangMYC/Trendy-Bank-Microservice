package com.trendy.transfer.transfer.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

public record InternalTransfer(
        String contractRefNo,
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
        LocalDate bookDate,
        LocalDate valueDate,
        String narrative,
        TransferStatus processStatus,
        String authStat,
        String makerId,
        LocalDateTime makerDtStamp,
        String checkerId,
        LocalDateTime checkerDtStamp,
        String checkerRemarks
) { }
