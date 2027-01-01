package com.trendy.transfer.transfer.port.out;

import com.trendy.transfer.transfer.application.dto.AmendTransferCommand;
import com.trendy.transfer.transfer.application.dto.AuthorizeTransferCommand;
import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitChannelTransferCommand;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import com.trendy.transfer.transfer.application.dto.TransferCounts;
import com.trendy.transfer.transfer.application.dto.TransferEntry;
import com.trendy.transfer.transfer.application.dto.TransferEvent;
import com.trendy.transfer.transfer.application.dto.TransferSearch;

import java.util.List;
import java.util.Optional;

public interface TransferPort {

    /**
     * Stores an unauthorized transfer and returns its contract reference. For a repeated request it
     * returns the reference of the first transfer and stores nothing.
     */
    String submit(SubmitTransferCommand command);

    /** As submit, but the transfer may already be posted when this returns. */
    String submitFromChannel(SubmitChannelTransferCommand command);

    /** Replaces all fields of a transfer that is not authorized, as a new version. */
    void amend(AmendTransferCommand command);

    void delete(String contractRefNo, String userId);

    /** One approval. The last one posts the transfer, unless its value date or its money has to come first. */
    void authorize(AuthorizeTransferCommand command);

    void reject(String contractRefNo, String checkerId, String remarks);

    void requestReversal(String contractRefNo, String userId, String reason, boolean keepCharges);

    /** Posts the opposite entries. */
    void approveReversal(String contractRefNo, String checkerId);

    void rejectReversal(String contractRefNo, String checkerId, String remarks);

    Optional<InternalTransfer> findByContractRefNo(String contractRefNo);

    List<InternalTransfer> search(TransferSearch search);

    TransferCounts count(String branchCode);

    List<TransferEvent> findEvents(String contractRefNo);

    List<TransferEntry> findEntries(String contractRefNo);
}
