package com.trendy.transfer.transfer.port.in;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;

public interface GetTransferUseCase {
    InternalTransfer getTransfer(String contractRefNo);
}
