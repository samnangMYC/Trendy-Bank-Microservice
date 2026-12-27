package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.port.in.AuthorizeTransferUseCase;
import com.trendy.transfer.transfer.port.in.GetTransferUseCase;
import com.trendy.transfer.transfer.port.in.RejectTransferUseCase;
import com.trendy.transfer.transfer.port.in.SubmitTransferUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Internal transfers")
@RestController
@RequestMapping("/api/v1/internal-transfers")
@RequiredArgsConstructor
public class InternalTransferController {

    private final SubmitTransferUseCase submitTransferUseCase;
    private final GetTransferUseCase getTransferUseCase;
    private final AuthorizeTransferUseCase authorizeTransferUseCase;
    private final RejectTransferUseCase rejectTransferUseCase;

    @Operation(
            summary = "TRF-001 Submit an internal transfer",
            description = "Holds the amount on the debit account. Balances change only after another user authorizes the transfer.")
    @ApiResponse(responseCode = "202", description = "Transfer stored, waiting for authorization", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Account not found")
    @ApiResponse(responseCode = "409", description = "sourceRef was already used")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping
    public ResponseEntity<InternalTransfer> submit(@Valid @RequestBody InternalTransferRequest request) {
        return ResponseEntity.accepted().body(submitTransferUseCase.submit(request.toCommand()));
    }

    @Operation(summary = "TRF-002 Get an internal transfer")
    @ApiResponse(responseCode = "200", description = "Transfer found", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @GetMapping("/{contractRefNo}")
    public InternalTransfer getTransfer(@PathVariable @Size(max = 16) String contractRefNo) {
        return getTransferUseCase.getTransfer(contractRefNo);
    }

    @Operation(
            summary = "TRF-003 Authorize an internal transfer",
            description = "Posts the debit and the credit. The accounts and the balance are checked again.")
    @ApiResponse(responseCode = "200", description = "Transfer posted", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @ApiResponse(responseCode = "409", description = "Transfer is not waiting for authorization")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/{contractRefNo}/authorize")
    public InternalTransfer authorize(
            @PathVariable @Size(max = 16) String contractRefNo,
            @Valid @RequestBody AuthorizeRequest request) {

        return authorizeTransferUseCase.authorize(contractRefNo, request.checkerId().trim());
    }

    @Operation(summary = "TRF-004 Reject an internal transfer", description = "Releases the held amount.")
    @ApiResponse(responseCode = "200", description = "Transfer rejected", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @ApiResponse(responseCode = "409", description = "Transfer is not waiting for authorization")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/{contractRefNo}/reject")
    public InternalTransfer reject(
            @PathVariable @Size(max = 16) String contractRefNo,
            @Valid @RequestBody RejectRequest request) {

        return rejectTransferUseCase.reject(
                contractRefNo, request.checkerId().trim(), request.remarks().trim());
    }
}
