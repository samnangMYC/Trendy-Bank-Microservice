package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountBalance;
import com.trendy.account.account.application.dto.AccountCreationResult;
import com.trendy.account.account.application.dto.AccountDetails;
import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.port.in.CreateAccountUseCase;
import com.trendy.account.account.port.in.GetAccountBalanceUseCase;
import com.trendy.account.account.port.in.GetAccountDetailsUseCase;
import com.trendy.account.account.port.in.SearchAccountsUseCase;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ModelAttribute;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;

import java.net.URI;

@RestController
@RequestMapping("/api/v1/accounts")
public class AccountController {

    private final CreateAccountUseCase createAccountUseCase;
    private final SearchAccountsUseCase searchAccountsUseCase;
    private final GetAccountDetailsUseCase getAccountDetailsUseCase;
    private final GetAccountBalanceUseCase getAccountBalanceUseCase;

    public AccountController(
            CreateAccountUseCase createAccountUseCase,
            SearchAccountsUseCase searchAccountsUseCase,
            GetAccountDetailsUseCase getAccountDetailsUseCase,
            GetAccountBalanceUseCase getAccountBalanceUseCase) {

        this.createAccountUseCase = createAccountUseCase;
        this.searchAccountsUseCase = searchAccountsUseCase;
        this.getAccountDetailsUseCase = getAccountDetailsUseCase;
        this.getAccountBalanceUseCase = getAccountBalanceUseCase;
    }

    @PostMapping
    public ResponseEntity<AccountResponse> createAccount(
            @Valid @RequestBody AccountRequest request) {

        AccountCreationResult result =
                createAccountUseCase.createAccount(request.toCommand());

        URI location = ServletUriComponentsBuilder
                .fromCurrentContextPath()
                .path("/api/v1/accounts/{accountNo}")
                .buildAndExpand(result.accountNo())
                .toUri();

        return ResponseEntity
                .created(location)
                .body(AccountResponse.from(result));
    }

    @GetMapping
    public ResponseEntity<AccountSearchResult> searchAccounts(
            @Valid @ModelAttribute AccountSearchRequest request) {

        return ResponseEntity.ok(
                searchAccountsUseCase.searchAccounts(request.toQuery()));
    }

    // ACC-003
    @GetMapping("/{accountNo}")
    public ResponseEntity<AccountDetails> getAccountDetails(
            @PathVariable @Size(max = 20) String accountNo,
            @RequestParam(required = false) @Size(max = 3) String branchCode) {

        return ResponseEntity.ok(
                getAccountDetailsUseCase.getAccountDetails(accountNo, blankToNull(branchCode)));
    }

    // ACC-005
    @GetMapping("/{accountNo}/balance")
    public ResponseEntity<AccountBalance> getAccountBalance(
            @PathVariable @Size(max = 20) String accountNo,
            @RequestParam(required = false) @Size(max = 3) String branchCode) {

        return ResponseEntity.ok(
                getAccountBalanceUseCase.getAccountBalance(accountNo, blankToNull(branchCode)));
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}