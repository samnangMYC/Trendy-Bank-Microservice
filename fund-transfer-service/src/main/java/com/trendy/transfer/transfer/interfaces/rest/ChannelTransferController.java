package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.TransferStatus;
import com.trendy.transfer.transfer.port.in.SubmitChannelTransferUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * For the servers of the channels only. It trusts the customer number, so it must not be reachable
 * from outside the bank until callers have to log in.
 */
@Tag(name = "Channel transfers")
@RestController
@RequestMapping("/api/v1/channel-transfers")
@RequiredArgsConstructor
public class ChannelTransferController {

    private final SubmitChannelTransferUseCase submitChannelTransferUseCase;

    @Operation(
            summary = "TRF-005 Submit a transfer from a channel",
            description = "Posts the transfer at once if the amount is within the automatic limit of the channel. "
                    + "Otherwise it waits for a checker, like a branch transfer. Repeating a request returns the first transfer.")
    @ApiResponse(responseCode = "200", description = "Transfer posted", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "202", description = "Transfer stored, waiting for authorization", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Account not found, or the debit account is not the customer's")
    @ApiResponse(responseCode = "409", description = "sourceRef was already used for another transfer, or an account is busy")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping
    public ResponseEntity<InternalTransfer> submit(@Valid @RequestBody ChannelTransferRequest request) {
        InternalTransfer transfer = submitChannelTransferUseCase.submitFromChannel(request.toCommand());
        HttpStatus status = transfer.processStatus() == TransferStatus.CAPTURED ? HttpStatus.ACCEPTED : HttpStatus.OK;
        return ResponseEntity.status(status).body(transfer);
    }
}
