package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.customer.application.dto.CreateCustomerCommand;
import com.trendy.customer.customer.application.dto.CustomerRegistrationResult;
import com.trendy.customer.customer.application.port.in.CreateCustomerUseCase;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/customers")
public class CustomerController {
    private final CreateCustomerUseCase createCustomerUseCase;

    public CustomerController(CreateCustomerUseCase createCustomerUseCase) {
        this.createCustomerUseCase = createCustomerUseCase;
    }

    @PostMapping
    public ResponseEntity<CustomerRegistrationResult> createCustomer(
            @Valid @RequestBody CreateCustomerCommand request
    ) {
        CustomerRegistrationResult result = createCustomerUseCase.createCustomer(request);
        return ResponseEntity.status(HttpStatus.CREATED).body(result);
    }
}
