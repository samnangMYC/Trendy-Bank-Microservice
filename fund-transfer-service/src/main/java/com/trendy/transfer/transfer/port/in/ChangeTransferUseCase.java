package com.trendy.transfer.transfer.port.in;

import com.trendy.transfer.transfer.application.dto.AmendTransferCommand;
import com.trendy.transfer.transfer.application.dto.InternalTransfer;

/** What the maker can do until the transfer is authorized. */
public interface ChangeTransferUseCase {
    InternalTransfer amend(AmendTransferCommand command);

    InternalTransfer delete(String contractRefNo, String userId);
}
