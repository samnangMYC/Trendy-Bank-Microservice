package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.port.in.ReverseTransferUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Reversal of transfers")
@RestController
@RequestMapping("/api/v1/internal-transfers/{contractRefNo}/reversal")
@RequiredArgsConstructor
public class TransferReversalController {

    private final ReverseTransferUseCase reverseTransferUseCase;

    @Operation(
            summary = "TRF-008 Ask to reverse a posted transfer",
            description = "Changes no balance. Another user has to approve it.")
    @ApiResponse(responseCode = "200", description = "Reversal requested", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @ApiResponse(responseCode = "409", description = "Transfer is not posted, or its reversal was already requested")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping
    public InternalTransfer request(
            @PathVariable @Size(max = 16) String contractRefNo,
            @Valid @RequestBody ReversalRequest request) {

        return reverseTransferUseCase.requestReversal(contractRefNo, request.userId().trim(),
                request.reason().trim(), Boolean.TRUE.equals(request.keepCharges()));
    }

    @Operation(
            summary = "TRF-009 Approve a reversal",
            description = "Posts the opposite entries on the date of today.")
    @ApiResponse(responseCode = "200", description = "Transfer reversed", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @ApiResponse(responseCode = "409", description = "No reversal is waiting for approval")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/approve")
    public InternalTransfer approve(
            @PathVariable @Size(max = 16) String contractRefNo,
            @Valid @RequestBody ApproveReversalRequest request) {

        return reverseTransferUseCase.approveReversal(contractRefNo, request.checkerId().trim());
    }

    @Operation(summary = "TRF-010 Reject a reversal", description = "The transfer stays posted. It can be requested again.")
    @ApiResponse(responseCode = "200", description = "Request rejected", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @ApiResponse(responseCode = "409", description = "No reversal is waiting for approval")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/reject")
    public InternalTransfer reject(
            @PathVariable @Size(max = 16) String contractRefNo,
            @Valid @RequestBody RejectRequest request) {

        return reverseTransferUseCase.rejectReversal(
                contractRefNo, request.checkerId().trim(), request.remarks().trim());
    }
}
