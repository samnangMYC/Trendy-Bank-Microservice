package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.port.in.AuthorizeTransferUseCase;
import com.trendy.transfer.transfer.port.in.ChangeTransferUseCase;
import com.trendy.transfer.transfer.port.in.GetTransferUseCase;
import com.trendy.transfer.transfer.port.in.RejectTransferUseCase;
import com.trendy.transfer.transfer.port.in.SubmitTransferUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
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
    private final ChangeTransferUseCase changeTransferUseCase;

    @Operation(
            summary = "TRF-001 Submit an internal transfer in a branch",
            description = "Holds the amount and its charges on the debit account. Balances change only after another user "
                    + "authorizes the transfer. Repeating a request returns the first transfer.")
    @ApiResponse(responseCode = "202", description = "Transfer stored, waiting for authorization", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Account not found")
    @ApiResponse(responseCode = "409", description = "sourceRef was already used for another transfer, an account is busy, or warnings have to be confirmed")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping
    public ResponseEntity<InternalTransfer> submit(@Valid @RequestBody InternalTransferRequest request) {
        return ResponseEntity.accepted().body(submitTransferUseCase.submit(request.toCommand()));
    }

    @Operation(
            summary = "TRF-001 Save an unfinished transfer on hold",
            description = "Holds no money and waits for nobody until the maker completes it with TRF-006.")
    @ApiResponse(responseCode = "201", description = "Transfer saved on hold", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Account not found")
    @ApiResponse(responseCode = "409", description = "sourceRef was already used for another transfer")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/hold")
    public ResponseEntity<InternalTransfer> hold(@Valid @RequestBody HoldTransferRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED).body(submitTransferUseCase.submit(request.toCommand()));
    }

    @Operation(
            summary = "TRF-006 Correct or complete a transfer",
            description = "For the maker, while the transfer is on hold, waits for a checker or was rejected. "
                    + "Replaces all fields; afterwards it waits for a checker again.")
    @ApiResponse(responseCode = "200", description = "New version saved", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer or account not found")
    @ApiResponse(responseCode = "409", description = "Transfer can no longer be changed, or warnings have to be confirmed")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PutMapping("/{contractRefNo}")
    public InternalTransfer amend(
            @PathVariable @Size(max = 16) String contractRefNo,
            @Valid @RequestBody AmendTransferRequest request) {

        return changeTransferUseCase.amend(request.toCommand(contractRefNo));
    }

    @Operation(
            summary = "TRF-007 Delete a transfer",
            description = "For the maker, before the authorization. It stays in the history as CANCELLED.")
    @ApiResponse(responseCode = "200", description = "Transfer cancelled", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @ApiResponse(responseCode = "409", description = "Transfer can no longer be deleted")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/{contractRefNo}/delete")
    public InternalTransfer delete(
            @PathVariable @Size(max = 16) String contractRefNo,
            @Valid @RequestBody UserRequest request) {

        return changeTransferUseCase.delete(contractRefNo, request.userId().trim());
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
            description = "Gives one approval. The last one that is needed posts the debit and the credit, and the accounts "
                    + "and the balance are checked again. processStatus tells the result: PROCESSED; CAPTURED if another "
                    + "user has to approve it too; PENDING_RELEASE if it waits for its value date; FUNDING_EXCEPTION if "
                    + "the money is not there, and then this call can be repeated.")
    @ApiResponse(responseCode = "200", description = "Transfer approved", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Transfer not found")
    @ApiResponse(responseCode = "409", description = "Transfer is not waiting for authorization, or warnings have to be confirmed")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/{contractRefNo}/authorize")
    public InternalTransfer authorize(
            @PathVariable @Size(max = 16) String contractRefNo,
            @Valid @RequestBody AuthorizeRequest request) {

        return authorizeTransferUseCase.authorize(request.toCommand(contractRefNo));
    }

    @Operation(summary = "TRF-004 Reject an internal transfer", description = "Releases the held amount. The maker can "
            + "correct or delete it; a transfer that was already approved is cancelled.")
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
