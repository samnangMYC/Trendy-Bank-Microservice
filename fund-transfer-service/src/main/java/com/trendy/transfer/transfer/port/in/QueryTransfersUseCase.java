package com.trendy.transfer.transfer.port.in;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.TransferCounts;
import com.trendy.transfer.transfer.application.dto.TransferEntry;
import com.trendy.transfer.transfer.application.dto.TransferEvent;
import com.trendy.transfer.transfer.application.dto.TransferSearch;

import java.util.List;

public interface QueryTransfersUseCase {
    List<InternalTransfer> search(TransferSearch search);

    /** @param branchCode null for all branches */
    TransferCounts count(String branchCode);

    List<TransferEvent> getEvents(String contractRefNo);

    List<TransferEntry> getEntries(String contractRefNo);
}
