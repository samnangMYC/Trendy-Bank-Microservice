package com.trendy.transfer.transfer.port.in;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;

public interface SubmitTransferUseCase {
    InternalTransfer submit(SubmitTransferCommand command);
}
