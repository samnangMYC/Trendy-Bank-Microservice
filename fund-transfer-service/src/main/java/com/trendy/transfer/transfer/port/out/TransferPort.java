package com.trendy.transfer.transfer.port.out;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;

import java.util.Optional;

public interface TransferPort {

    /** Stores an unauthorized transfer and returns its contract reference. */
    String submit(SubmitTransferCommand command);

    /** Authorizes and posts the transfer. */
    void authorize(String contractRefNo, String checkerId);

    void reject(String contractRefNo, String checkerId, String remarks);

    Optional<InternalTransfer> findByContractRefNo(String contractRefNo);
}
