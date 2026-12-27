package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountBalance;
import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.AccountStatus;
import com.trendy.account.account.application.dto.SearchAccountsQuery;
import com.trendy.account.account.exception.AccountNotFoundException;
import com.trendy.account.account.exception.AmbiguousAccountException;
import com.trendy.account.account.exception.CustomerNotFoundException;
import com.trendy.account.account.port.in.CreateAccountUseCase;
import com.trendy.account.account.port.in.GetAccountBalanceUseCase;
import com.trendy.account.account.port.in.GetAccountDetailsUseCase;
import com.trendy.account.account.port.in.GetCustomerAccountsUseCase;
import com.trendy.account.account.port.in.SearchAccountsUseCase;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.math.BigDecimal;
import java.util.List;

import static org.hamcrest.Matchers.startsWith;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest({AccountController.class, CustomerAccountController.class})
class AccountLookupControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private CreateAccountUseCase createAccountUseCase;

    @MockitoBean
    private SearchAccountsUseCase searchAccountsUseCase;

    @MockitoBean
    private GetAccountDetailsUseCase detailsUseCase;

    @MockitoBean
    private GetAccountBalanceUseCase balanceUseCase;

    @MockitoBean
    private GetCustomerAccountsUseCase customerAccountsUseCase;

    @Test
    void returnsBalance() throws Exception {
        BigDecimal zero = BigDecimal.ZERO;
        when(balanceUseCase.getAccountBalance("0010001", "001")).thenReturn(new AccountBalance(
                "0010001", "001", "123", "USD", zero, new BigDecimal("150.500"),
                new BigDecimal("100.500"), new BigDecimal("50"), zero, zero, zero, zero, zero,
                zero, AccountStatus.ACTIVE));

        mockMvc.perform(get("/api/v1/accounts/0010001/balance").param("branchCode", "001"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentBalance").value(150.5))
                .andExpect(jsonPath("$.availableBalance").value(100.5))
                .andExpect(jsonPath("$.status").value("ACTIVE"));
    }

    @Test
    void unknownAccountIs404() throws Exception {
        when(detailsUseCase.getAccountDetails("999", null))
                .thenThrow(new AccountNotFoundException());

        mockMvc.perform(get("/api/v1/accounts/999").param("branchCode", " "))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error").value("ACCOUNT_NOT_FOUND"));
    }

    @Test
    void ambiguousAccountIs409() throws Exception {
        when(balanceUseCase.getAccountBalance("999", null))
                .thenThrow(new AmbiguousAccountException());

        mockMvc.perform(get("/api/v1/accounts/999/balance"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error").value("BRANCH_CODE_REQUIRED"));
    }

    @Test
    void customerAccountsUseDefaultPaging() throws Exception {
        when(customerAccountsUseCase.getCustomerAccounts("123", 0, 20))
                .thenReturn(AccountSearchResult.of(List.of(),
                        new SearchAccountsQuery(null, "123", null, null, null, null, 0, 20), 0));

        mockMvc.perform(get("/api/v1/customers/123/accounts"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isEmpty())
                .andExpect(jsonPath("$.size").value(20));
    }

    @Test
    void unknownCustomerIs404() throws Exception {
        when(customerAccountsUseCase.getCustomerAccounts("999", 0, 20))
                .thenThrow(new CustomerNotFoundException());

        mockMvc.perform(get("/api/v1/customers/999/accounts"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error").value("CUSTOMER_NOT_FOUND"));
    }

    @ParameterizedTest
    @CsvSource({
            "/api/v1/accounts/123456789012345678901, accountNo",
            "/api/v1/accounts/1/balance?branchCode=0001, branchCode",
            "/api/v1/customers/12A/accounts, customerNo",
            "/api/v1/customers/1/accounts?size=101, size",
            "/api/v1/customers/1/accounts?page=abc, page"
    })
    void rejectsInvalidParameters(String url, String field) throws Exception {
        mockMvc.perform(get(url))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.message").value(startsWith(field + ":")));

        verifyNoInteractions(detailsUseCase, balanceUseCase, customerAccountsUseCase);
    }
}
