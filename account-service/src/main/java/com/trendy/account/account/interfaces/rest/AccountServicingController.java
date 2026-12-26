package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountServiceRequest;
import com.trendy.account.account.port.in.SubmitAccountClosureUseCase;
import com.trendy.account.account.port.in.SubmitStatusActionUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Both endpoints answer 202: the request is stored and waits for another user's authorization.
 */
@Tag(name = "Account servicing")
@RestController
@RequestMapping("/api/v1/accounts/{accountNo}")
@RequiredArgsConstructor
public class AccountServicingController {

    private final SubmitStatusActionUseCase submitStatusActionUseCase;
    private final SubmitAccountClosureUseCase submitAccountClosureUseCase;

    @Operation(
            summary = "ACC-006 Request a status change",
            description = "The account changes only after another user authorizes the request.")
    @ApiResponse(responseCode = "202", description = "Request stored, waiting for authorization", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Account not found")
    @ApiResponse(responseCode = "409", description = "Status already set, another request is waiting, or branchCode is required")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/status-actions")
    public ResponseEntity<AccountServiceRequest> submitStatusAction(
            @PathVariable @Size(max = 20) String accountNo,
            @RequestParam(required = false) @Size(max = 3) String branchCode,
            @Valid @RequestBody StatusActionRequest request) {

        return ResponseEntity.accepted().body(
                submitStatusActionUseCase.submitStatusAction(
                        request.toCommand(accountNo, blankToNull(branchCode))));
    }

    @Operation(
            summary = "ACC-007 Request account closure",
            description = "The account changes only after another user authorizes the request. An offset account is required unless the balance is zero.")
    @ApiResponse(responseCode = "202", description = "Request stored, waiting for authorization", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Account not found")
    @ApiResponse(responseCode = "409", description = "Another request is waiting, or branchCode is required")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/closure")
    public ResponseEntity<AccountServiceRequest> submitClosure(
            @PathVariable @Size(max = 20) String accountNo,
            @RequestParam(required = false) @Size(max = 3) String branchCode,
            @Valid @RequestBody ClosureRequest request) {

        return ResponseEntity.accepted().body(
                submitAccountClosureUseCase.submitClosure(
                        request.toCommand(accountNo, blankToNull(branchCode))));
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
