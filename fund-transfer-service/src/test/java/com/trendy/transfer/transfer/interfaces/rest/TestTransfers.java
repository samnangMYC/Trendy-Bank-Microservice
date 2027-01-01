package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.TransferStatus;

import java.math.BigDecimal;
import java.time.LocalDate;

final class TestTransfers {

    private TestTransfers() {
    }

    static InternalTransfer transfer(String sourceCode, TransferStatus status) {
        LocalDate today = LocalDate.now();
        return new InternalTransfer("FT1", sourceCode, "S1", "IFTK", "001", "1", "Debit", "001", "2", "Credit",
                "KHR", new BigDecimal("250.50"), new BigDecimal("1.10"), today, today, "Rent", status, "U",
                "LABMAKER", today.atStartOfDay(), null, null, null,
                "001", 1, 0, 1, null, null, null, null, null);
    }
}
