package com.trendy.transfer.transfer.port.in;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;

/** One user asks for the reversal of a posted transfer, another one decides. */
public interface ReverseTransferUseCase {
    InternalTransfer requestReversal(String contractRefNo, String userId, String reason, boolean keepCharges);

    InternalTransfer approveReversal(String contractRefNo, String checkerId);

    InternalTransfer rejectReversal(String contractRefNo, String checkerId, String remarks);
}
