package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.AccountStatus;
import com.trendy.account.account.application.dto.AccountSummary;
import com.trendy.account.account.application.dto.SearchAccountsQuery;
import com.trendy.account.account.exception.CoreBankingIntegrationException;
import com.trendy.account.account.port.in.CreateAccountUseCase;
import com.trendy.account.account.port.in.GetAccountBalanceUseCase;
import com.trendy.account.account.port.in.GetAccountDetailsUseCase;
import com.trendy.account.account.port.in.SearchAccountsUseCase;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;
import java.util.List;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.startsWith;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(AccountController.class)
class AccountControllerSearchTest {

    private static final String URL = "/api/v1/accounts";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private CreateAccountUseCase createAccountUseCase;

    @MockitoBean
    private SearchAccountsUseCase searchAccountsUseCase;

    @MockitoBean
    private GetAccountDetailsUseCase getAccountDetailsUseCase;

    @MockitoBean
    private GetAccountBalanceUseCase getAccountBalanceUseCase;

    @Test
    void appliesDefaultsWhenNoParametersAreGiven() throws Exception {
        SearchAccountsQuery expected =
                new SearchAccountsQuery(null, null, null, null, null, null, 0, 20);
        when(searchAccountsUseCase.searchAccounts(expected))
                .thenReturn(AccountSearchResult.of(List.of(), expected, 0));

        mockMvc.perform(get(URL))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isEmpty())
                .andExpect(jsonPath("$.size").value(20))
                .andExpect(jsonPath("$.totalPages").value(0));
    }

    @Test
    void normalizesFiltersAndReturnsPage() throws Exception {
        SearchAccountsQuery expected = new SearchAccountsQuery(
                "SOK", "123", "001", null, "USD", AccountStatus.ACTIVE, 1, 10);
        AccountSummary account = new AccountSummary(
                "0010001", "123", "Sok Dara", "001", "Head Office", "SAVING", "Savings", "USD", "Savings",
                "S", "S", LocalDate.of(2026, 1, 15), AccountStatus.ACTIVE);
        when(searchAccountsUseCase.searchAccounts(expected))
                .thenReturn(AccountSearchResult.of(List.of(account), expected, 11));

        mockMvc.perform(get(URL)
                        .param("search", " sok ")
                        .param("customerNo", "123")
                        .param("branchCode", "001")
                        .param("accountClass", "")
                        .param("currency", "usd")
                        .param("status", "ACTIVE")
                        .param("page", "1")
                        .param("size", "10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].accountNo").value("0010001"))
                .andExpect(jsonPath("$.content[0].branchName").value("Head Office"))
                .andExpect(jsonPath("$.content[0].acOpenDate").value("2026-01-15"))
                .andExpect(jsonPath("$.content[0].status").value("ACTIVE"))
                .andExpect(jsonPath("$.totalElements").value(11))
                .andExpect(jsonPath("$.totalPages").value(2));

        verify(searchAccountsUseCase).searchAccounts(expected);
    }

    @ParameterizedTest
    @CsvSource({
            "page, -1", "page, abc", "size, 0", "size, 101",
            "customerNo, 12A", "currency, US", "branchCode, 0001", "status, UNKNOWN"
    })
    void rejectsInvalidParameters(String name, String value) throws Exception {
        mockMvc.perform(get(URL).param(name, value))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.message").value(startsWith(name + ":")))
                .andExpect(jsonPath("$.message").value(not(containsString("java."))));

        verifyNoInteractions(searchAccountsUseCase);
    }

    @Test
    void hidesDatabaseDetailsWhenCoreBankingFails() throws Exception {
        when(searchAccountsUseCase.searchAccounts(any()))
                .thenThrow(new CoreBankingIntegrationException("ORA-00942", null));

        mockMvc.perform(get(URL))
                .andExpect(status().isBadGateway())
                .andExpect(jsonPath("$.error").value("CORE_BANKING_ERROR"))
                .andExpect(jsonPath("$.message").value(not(containsString("ORA-"))));
    }

    @Test
    void malformedCreateBodyIsABadRequest() throws Exception {
        mockMvc.perform(post(URL).contentType(MediaType.APPLICATION_JSON).content("{"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error").value("INVALID_REQUEST_BODY"));
    }
}
