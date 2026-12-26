package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.port.in.GetCustomerAccountsUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Pattern;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Customers")
@RestController
@RequestMapping("/api/v1/customers/{customerNo}/accounts")
@RequiredArgsConstructor
public class CustomerAccountController {

    private final GetCustomerAccountsUseCase getCustomerAccountsUseCase;

    @Operation(
            summary = "ACC-004 Get a customer's accounts",
            description = "Empty page if the customer has no accounts.")
    @ApiResponse(responseCode = "200", description = "A page of accounts", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Customer not found")
    @GetMapping
    public ResponseEntity<AccountSearchResult> getCustomerAccounts(
            @PathVariable
            @Pattern(
                    regexp = "[0-9]{1,9}",
                    message = "Customer number must contain 1 to 9 digits"
            )
            String customerNo,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(100) int size) {

        return ResponseEntity.ok(
                getCustomerAccountsUseCase.getCustomerAccounts(customerNo, page, size));
    }
}
