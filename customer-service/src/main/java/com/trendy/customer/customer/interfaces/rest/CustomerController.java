package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerRegistrationResult;
import com.trendy.customer.customer.application.dto.CustomerSummary;
import com.trendy.customer.customer.application.dto.SearchCustomersQuery;
import com.trendy.customer.customer.application.port.in.CreateCustomerUseCase;
import com.trendy.customer.customer.application.port.in.GetCustomerDetailsUseCase;
import com.trendy.customer.customer.application.port.in.SearchCustomersUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@Tag(name = "Customers")
@RestController
@RequestMapping("/api/v1/customers")
@RequiredArgsConstructor
public class CustomerController {
    private final CreateCustomerUseCase createCustomerUseCase;
    private final SearchCustomersUseCase searchCustomersUseCase;
    private final GetCustomerDetailsUseCase getCustomerDetailsUseCase;

    @Operation(
            summary = "CUS-001 Create a customer draft",
            description = "The draft waits for authorization by another user.")
    @ApiResponse(responseCode = "201", description = "Draft created", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "409", description = "Customer number already exists")
    @PostMapping
    public ResponseEntity<CustomerRegistrationResult> createCustomer(
            @Valid @RequestBody CreateCustomerRequest request
    ) {
        CustomerRegistrationResult result = createCustomerUseCase.createCustomer(request.toCommand());
        return ResponseEntity.status(HttpStatus.CREATED).body(result);
    }

    @Operation(
            summary = "CUS-002 Search customers",
            description = "Every filter is optional.")
    @ApiResponse(responseCode = "200", description = "A page of customers", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @GetMapping
    public ResponseEntity<PageResult<CustomerSummary>> searchCustomers(
            @RequestParam(required = false) String search,
            @RequestParam(required = false) String customerType,
            @RequestParam(required = false) String customerCategory,
            @RequestParam(required = false) String localBranch,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(100) int size) {

        SearchCustomersQuery query = new SearchCustomersQuery(
                search,
                customerType,
                customerCategory,
                localBranch,
                page,
                size
        );

        return ResponseEntity.ok(searchCustomersUseCase.search(query));
    }

    @Operation(summary = "CUS-003 Get customer details")
    @ApiResponse(responseCode = "200", description = "Customer details", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "404", description = "Customer not found")
    @GetMapping("/{customerId}")
    public ResponseEntity<CustomerSummary> getCustomerDetails(
            @PathVariable String customerId) {
        return ResponseEntity.ok(
                getCustomerDetailsUseCase.getCustomerDetails(customerId)
        );
    }
}
