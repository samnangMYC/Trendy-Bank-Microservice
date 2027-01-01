package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.TransferCounts;
import com.trendy.transfer.transfer.application.dto.TransferEntry;
import com.trendy.transfer.transfer.application.dto.TransferEvent;
import com.trendy.transfer.transfer.application.dto.TransferSearch;
import com.trendy.transfer.transfer.application.dto.TransferStatus;
import com.trendy.transfer.transfer.port.in.QueryTransfersUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/** Work lists of makers and checkers, and the details that a checker needs. */
@Tag(name = "Transfer queues and history")
@RestController
@RequestMapping("/api/v1/internal-transfers")
@RequiredArgsConstructor
public class TransferQueryController {

    private final QueryTransfersUseCase queryTransfersUseCase;

    @Operation(
            summary = "TRF-011 List transfers",
            description = "The oldest first. status=CAPTURED is the queue of the checkers, reversalStatus=REQUESTED "
                    + "the queue of reversals.")
    @ApiResponse(responseCode = "200", description = "One page, empty after the last one", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @GetMapping
    public List<InternalTransfer> search(
            @RequestParam(required = false) TransferStatus status,
            @RequestParam(required = false) @Size(max = 3) String branch,
            @RequestParam(required = false) @Pattern(regexp = "REQUESTED|REJECTED|COMPLETED") String reversalStatus,
            @RequestParam(defaultValue = "0") @Min(0) @Max(100000) int page,
            @RequestParam(defaultValue = "50") @Min(1) @Max(200) int size) {

        return queryTransfersUseCase.search(new TransferSearch(status, branch, reversalStatus, page, size));
    }

    @Operation(summary = "TRF-012 Count the transfers of each queue")
    @ApiResponse(responseCode = "200", description = "Number of transfers in each status", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @GetMapping("/counts")
    public TransferCounts count(@RequestParam(required = false) @Size(max = 3) String branch) {
        return queryTransfersUseCase.count(branch);
    }

    @Operation(summary = "TRF-013 Get the events of a transfer")
    @ApiResponse(responseCode = "200", description = "Events in order", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @GetMapping("/{contractRefNo}/events")
    public List<TransferEvent> getEvents(@PathVariable @Size(max = 16) String contractRefNo) {
        return queryTransfersUseCase.getEvents(contractRefNo);
    }

    @Operation(summary = "TRF-014 Get the accounting entries of a transfer")
    @ApiResponse(responseCode = "200", description = "Entries in order; none before it is posted", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @GetMapping("/{contractRefNo}/entries")
    public List<TransferEntry> getEntries(@PathVariable @Size(max = 16) String contractRefNo) {
        return queryTransfersUseCase.getEntries(contractRefNo);
    }
}
