package com.trendy.transfer.transfer.usecase;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import com.trendy.transfer.transfer.exception.TransferError;
import com.trendy.transfer.transfer.exception.TransferException;
import com.trendy.transfer.transfer.port.in.AuthorizeTransferUseCase;
import com.trendy.transfer.transfer.port.in.GetTransferUseCase;
import com.trendy.transfer.transfer.port.in.RejectTransferUseCase;
import com.trendy.transfer.transfer.port.in.SubmitTransferUseCase;
import com.trendy.transfer.transfer.port.out.TransferPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class InternalTransferService implements SubmitTransferUseCase, GetTransferUseCase,
        AuthorizeTransferUseCase, RejectTransferUseCase {

    private final TransferPort transferPort;

    @Override
    public InternalTransfer submit(SubmitTransferCommand command) {
        return getTransfer(transferPort.submit(command));
    }

    @Override
    public InternalTransfer authorize(String contractRefNo, String checkerId) {
        transferPort.authorize(contractRefNo, checkerId);
        return getTransfer(contractRefNo);
    }

    @Override
    public InternalTransfer reject(String contractRefNo, String checkerId, String remarks) {
        transferPort.reject(contractRefNo, checkerId, remarks);
        return getTransfer(contractRefNo);
    }

    @Override
    public InternalTransfer getTransfer(String contractRefNo) {
        return transferPort.findByContractRefNo(contractRefNo)
                .orElseThrow(() -> new TransferException(
                        TransferError.TRANSFER_NOT_FOUND, "Transfer does not exist."));
    }
}
