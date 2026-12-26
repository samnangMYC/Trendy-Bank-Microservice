package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerChange;
import com.trendy.customer.customer.application.dto.CustomerProfile;
import com.trendy.customer.customer.application.dto.DuplicateCheckResult;
import com.trendy.customer.customer.application.port.in.CheckDuplicateCustomersUseCase;
import com.trendy.customer.customer.application.port.in.GetCustomerHistoryUseCase;
import com.trendy.customer.customer.application.port.in.GetCustomerProfileUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

/** Read-only views on customers beyond the plain record. */
@Tag(name = "Customers")
@RestController
@RequestMapping("/api/v1/customers")
@RequiredArgsConstructor
public class CustomerInsightController {

    private final GetCustomerProfileUseCase getCustomerProfileUseCase;
    private final CheckDuplicateCustomersUseCase checkDuplicateCustomersUseCase;
    private final GetCustomerHistoryUseCase getCustomerHistoryUseCase;

    @Operation(
            summary = "CUS-005 Get the consolidated profile",
            description = "Details, status, KYC, relationships and any request waiting for authorization.")
    @ApiResponse(responseCode = "200", description = "Customer profile", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Customer not found")
    @GetMapping("/{customerId}/profile")
    public ResponseEntity<CustomerProfile> getCustomerProfile(
            @PathVariable @Size(max = 9) String customerId) {

        return ResponseEntity.ok(getCustomerProfileUseCase.getCustomerProfile(customerId));
    }

    @Operation(
            summary = "CUS-006 Check for duplicate customers",
            description = "A person's name counts only together with the date of birth.")
    @ApiResponse(responseCode = "200", description = "Matching customers, strongest first", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    // POST keeps personal data out of URLs and access logs.
    @PostMapping("/duplicate-checks")
    public ResponseEntity<DuplicateCheckResult> checkDuplicates(
            @Valid @RequestBody DuplicateCheckRequest request) {

        return ResponseEntity.ok(checkDuplicateCustomersUseCase.checkDuplicates(request.toQuery()));
    }

    @Operation(
            summary = "CUS-007 Get the change history",
            description = "Newest change first.")
    @ApiResponse(responseCode = "200", description = "A page of changed fields", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Customer not found")
    @GetMapping("/{customerId}/history")
    public ResponseEntity<PageResult<CustomerChange>> getCustomerHistory(
            @PathVariable @Size(max = 9) String customerId,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(100) int size) {

        return ResponseEntity.ok(getCustomerHistoryUseCase.getCustomerHistory(customerId, page, size));
    }
}
