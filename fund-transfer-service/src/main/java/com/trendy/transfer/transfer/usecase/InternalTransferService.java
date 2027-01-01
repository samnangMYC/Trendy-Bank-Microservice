package com.trendy.transfer.transfer.usecase;

import com.trendy.transfer.transfer.application.dto.AmendTransferCommand;
import com.trendy.transfer.transfer.application.dto.AuthorizeTransferCommand;
import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitChannelTransferCommand;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import com.trendy.transfer.transfer.application.dto.TransferCounts;
import com.trendy.transfer.transfer.application.dto.TransferEntry;
import com.trendy.transfer.transfer.application.dto.TransferEvent;
import com.trendy.transfer.transfer.application.dto.TransferSearch;
import com.trendy.transfer.transfer.exception.TransferError;
import com.trendy.transfer.transfer.exception.TransferException;
import com.trendy.transfer.transfer.port.in.AuthorizeTransferUseCase;
import com.trendy.transfer.transfer.port.in.ChangeTransferUseCase;
import com.trendy.transfer.transfer.port.in.GetTransferUseCase;
import com.trendy.transfer.transfer.port.in.QueryTransfersUseCase;
import com.trendy.transfer.transfer.port.in.RejectTransferUseCase;
import com.trendy.transfer.transfer.port.in.ReverseTransferUseCase;
import com.trendy.transfer.transfer.port.in.SubmitChannelTransferUseCase;
import com.trendy.transfer.transfer.port.in.SubmitTransferUseCase;
import com.trendy.transfer.transfer.port.out.TransferPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
@RequiredArgsConstructor
public class InternalTransferService implements SubmitTransferUseCase, SubmitChannelTransferUseCase,
        GetTransferUseCase, AuthorizeTransferUseCase, RejectTransferUseCase, ChangeTransferUseCase,
        ReverseTransferUseCase, QueryTransfersUseCase {

    private final TransferPort transferPort;

    @Override
    public InternalTransfer submit(SubmitTransferCommand command) {
        return getTransfer(transferPort.submit(command));
    }

    @Override
    public InternalTransfer submitFromChannel(SubmitChannelTransferCommand command) {
        return getTransfer(transferPort.submitFromChannel(command));
    }

    @Override
    public InternalTransfer authorize(AuthorizeTransferCommand command) {
        transferPort.authorize(command);
        return getTransfer(command.contractRefNo());
    }

    @Override
    public InternalTransfer reject(String contractRefNo, String checkerId, String remarks) {
        transferPort.reject(contractRefNo, checkerId, remarks);
        return getTransfer(contractRefNo);
    }

    @Override
    public InternalTransfer amend(AmendTransferCommand command) {
        transferPort.amend(command);
        return getTransfer(command.contractRefNo());
    }

    @Override
    public InternalTransfer delete(String contractRefNo, String userId) {
        transferPort.delete(contractRefNo, userId);
        return getTransfer(contractRefNo);
    }

    @Override
    public InternalTransfer requestReversal(
            String contractRefNo, String userId, String reason, boolean keepCharges) {

        transferPort.requestReversal(contractRefNo, userId, reason, keepCharges);
        return getTransfer(contractRefNo);
    }

    @Override
    public InternalTransfer approveReversal(String contractRefNo, String checkerId) {
        transferPort.approveReversal(contractRefNo, checkerId);
        return getTransfer(contractRefNo);
    }

    @Override
    public InternalTransfer rejectReversal(String contractRefNo, String checkerId, String remarks) {
        transferPort.rejectReversal(contractRefNo, checkerId, remarks);
        return getTransfer(contractRefNo);
    }

    @Override
    public List<InternalTransfer> search(TransferSearch search) {
        return transferPort.search(search);
    }

    @Override
    public TransferCounts count(String branchCode) {
        return transferPort.count(branchCode);
    }

    // An unknown transfer is an error, not a transfer without events.
    @Override
    public List<TransferEvent> getEvents(String contractRefNo) {
        getTransfer(contractRefNo);
        return transferPort.findEvents(contractRefNo);
    }

    @Override
    public List<TransferEntry> getEntries(String contractRefNo) {
        getTransfer(contractRefNo);
        return transferPort.findEntries(contractRefNo);
    }

    @Override
    public InternalTransfer getTransfer(String contractRefNo) {
        return transferPort.findByContractRefNo(contractRefNo)
                .orElseThrow(() -> new TransferException(
                        TransferError.TRANSFER_NOT_FOUND, "Transfer does not exist."));
    }
}
