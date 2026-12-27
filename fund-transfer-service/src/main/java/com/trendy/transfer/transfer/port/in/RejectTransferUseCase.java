package com.trendy.transfer.transfer.port.in;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;

public interface RejectTransferUseCase {
    InternalTransfer reject(String contractRefNo, String checkerId, String remarks);
}
