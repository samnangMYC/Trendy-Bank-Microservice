package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.customer.application.dto.CustomerServiceRequest;
import com.trendy.customer.customer.application.dto.CustomerStatusAction;
import com.trendy.customer.customer.application.dto.CustomerUpdateResult;
import com.trendy.customer.customer.application.dto.CustomerUpdateResult.UpdateStatus;
import com.trendy.customer.customer.application.dto.SubmitStatusRequestCommand;
import com.trendy.customer.customer.application.port.in.SubmitStatusRequestUseCase;
import com.trendy.customer.customer.application.port.in.UpdateCustomerUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

/** Changes to existing customers. 202 means the request waits for another user's authorization. */
@Tag(name = "Customer servicing")
@RestController
@RequestMapping("/api/v1/customers/{customerId}")
@RequiredArgsConstructor
public class CustomerServicingController {

    private final UpdateCustomerUseCase updateCustomerUseCase;
    private final SubmitStatusRequestUseCase submitStatusRequestUseCase;

    @Operation(
            summary = "CUS-004 Update a customer",
            description = "Fields left out stay unchanged; null clears a field. modNo comes from the profile.")
    @ApiResponse(responseCode = "200", description = "Draft updated", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "202", description = "Update stored, waiting for authorization", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Customer not found")
    @ApiResponse(responseCode = "409", description = "Customer changed meanwhile, or another request is waiting")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PatchMapping
    public ResponseEntity<CustomerUpdateResult> updateCustomer(
            @PathVariable @Size(max = 9) String customerId,
            @Valid @RequestBody UpdateCustomerRequest request) {

        CustomerUpdateResult result = updateCustomerUseCase.updateCustomer(request.toCommand(customerId));
        HttpStatus status = result.status() == UpdateStatus.APPLIED ? HttpStatus.OK : HttpStatus.ACCEPTED;
        return ResponseEntity.status(status).body(result);
    }

    @Operation(
            summary = "CUS-008 Request deactivation",
            description = "The customer changes only after another user authorizes the request.")
    @ApiResponse(responseCode = "202", description = "Request stored, waiting for authorization", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Customer not found")
    @ApiResponse(responseCode = "409", description = "Another request is waiting")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/deactivation-requests")
    public ResponseEntity<CustomerServiceRequest> requestDeactivation(
            @PathVariable @Size(max = 9) String customerId,
            @Valid @RequestBody StatusRequestBody request) {

        return submit(request.toCommand(customerId, CustomerStatusAction.DEACTIVATE));
    }

    @Operation(
            summary = "CUS-009 Request reactivation",
            description = "The customer changes only after another user authorizes the request.")
    @ApiResponse(responseCode = "202", description = "Request stored, waiting for authorization", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Customer not found")
    @ApiResponse(responseCode = "409", description = "Customer is already active, or another request is waiting")
    @ApiResponse(responseCode = "422", description = "Refused by a business rule")
    @PostMapping("/reactivation-requests")
    public ResponseEntity<CustomerServiceRequest> requestReactivation(
            @PathVariable @Size(max = 9) String customerId,
            @Valid @RequestBody StatusRequestBody request) {

        return submit(request.toCommand(customerId, CustomerStatusAction.REACTIVATE));
    }

    private ResponseEntity<CustomerServiceRequest> submit(SubmitStatusRequestCommand command) {
        return ResponseEntity.accepted().body(submitStatusRequestUseCase.submitStatusRequest(command));
    }
}
