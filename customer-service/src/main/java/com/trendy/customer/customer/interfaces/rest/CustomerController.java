package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.customer.application.dto.*;
import com.trendy.customer.customer.application.port.in.CreateCustomerUseCase;
import com.trendy.customer.customer.application.port.in.GetCustomerDetailsUseCase;
import com.trendy.customer.customer.application.port.in.SearchCustomersUseCase;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/customers")
@RequiredArgsConstructor
public class CustomerController {
    private final CreateCustomerUseCase createCustomerUseCase;
    private final SearchCustomersUseCase searchCustomersUseCase;
    private final GetCustomerDetailsUseCase getCustomerDetailsUseCase;

    @PostMapping
    public ResponseEntity<CustomerRegistrationResult> createCustomer(
            @Valid @RequestBody CreateCustomerCommand request
    ) {
        CustomerRegistrationResult result = createCustomerUseCase.createCustomer(request);
        return ResponseEntity.status(HttpStatus.CREATED).body(result);
    }
    @GetMapping
    public ResponseEntity<CustomerSearchResult> searchCustomers(
            @RequestParam(required = false) String search,
            @RequestParam(required = false) String customerType,
            @RequestParam(required = false) String customerCategory,
            @RequestParam(required = false) String localBranch,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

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

    @GetMapping("/{customerId}")
    public ResponseEntity<CustomerSummary> getCustomerDetails(
            @PathVariable String customerId) {
        return ResponseEntity.ok(
                getCustomerDetailsUseCase.getCustomerDetails(customerId)
        );
    }

}
