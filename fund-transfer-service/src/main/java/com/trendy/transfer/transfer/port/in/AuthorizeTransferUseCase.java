package com.trendy.transfer.transfer.port.in;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;

public interface AuthorizeTransferUseCase {
    InternalTransfer authorize(String contractRefNo, String checkerId);
}
