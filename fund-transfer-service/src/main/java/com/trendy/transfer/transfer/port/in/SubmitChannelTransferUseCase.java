package com.trendy.transfer.transfer.port.in;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitChannelTransferCommand;

public interface SubmitChannelTransferUseCase {
    InternalTransfer submitFromChannel(SubmitChannelTransferCommand command);
}
