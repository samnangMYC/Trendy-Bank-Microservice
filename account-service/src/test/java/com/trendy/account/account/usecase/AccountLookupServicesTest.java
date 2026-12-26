package com.trendy.account.account.usecase;

import com.trendy.account.account.application.dto.AccountBalance;
import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.AccountStatus;
import com.trendy.account.account.application.dto.SearchAccountsQuery;
import com.trendy.account.account.exception.AccountNotFoundException;
import com.trendy.account.account.exception.AmbiguousAccountException;
import com.trendy.account.account.exception.CustomerNotFoundException;
import com.trendy.account.account.port.out.AccountQueryPort;
import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class AccountLookupServicesTest {

    private static final SearchAccountsQuery CUSTOMER_QUERY =
            new SearchAccountsQuery(null, "123", null, null, null, null, 0, 20);

    private final AccountQueryPort port = mock(AccountQueryPort.class);
    private final GetAccountService accounts = new GetAccountService(port);
    private final GetCustomerAccountsService customerAccounts = new GetCustomerAccountsService(port);

    @Test
    void returnsTheOnlyMatch() {
        AccountBalance balance = balance("001");
        when(port.findBalances("1", null)).thenReturn(List.of(balance));

        assertThat(accounts.getAccountBalance("1", null)).isSameAs(balance);
    }

    @Test
    void unknownAccountIsNotFound() {
        when(port.findDetails("1", "001")).thenReturn(List.of());

        assertThatThrownBy(() -> accounts.getAccountDetails("1", "001"))
                .isInstanceOf(AccountNotFoundException.class);
    }

    @Test
    void refusesToChooseBetweenBranches() {
        when(port.findBalances("1", null)).thenReturn(List.of(balance("001"), balance("002")));

        assertThatThrownBy(() -> accounts.getAccountBalance("1", null))
                .isInstanceOf(AmbiguousAccountException.class);
    }

    @Test
    void customerWithoutAccountsGetsAnEmptyPage() {
        AccountSearchResult empty = AccountSearchResult.of(List.of(), CUSTOMER_QUERY, 0);
        when(port.search(CUSTOMER_QUERY)).thenReturn(empty);
        when(port.customerExists("123")).thenReturn(true);

        assertThat(customerAccounts.getCustomerAccounts("123", 0, 20)).isEqualTo(empty);
    }

    @Test
    void unknownCustomerIsNotFound() {
        when(port.search(CUSTOMER_QUERY))
                .thenReturn(AccountSearchResult.of(List.of(), CUSTOMER_QUERY, 0));

        assertThatThrownBy(() -> customerAccounts.getCustomerAccounts("123", 0, 20))
                .isInstanceOf(CustomerNotFoundException.class);
    }

    private static AccountBalance balance(String branchCode) {
        BigDecimal zero = BigDecimal.ZERO;
        return new AccountBalance("1", branchCode, "123", "USD", zero, zero, zero, zero, zero,
                zero, zero, zero, zero, zero, AccountStatus.ACTIVE);
    }
}
