package com.trendy.account.account.usecase;

import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.SearchAccountsQuery;
import com.trendy.account.account.exception.CustomerNotFoundException;
import com.trendy.account.account.port.in.GetCustomerAccountsUseCase;
import com.trendy.account.account.port.out.AccountQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class GetCustomerAccountsService implements GetCustomerAccountsUseCase {

    private final AccountQueryPort accountQueryPort;

    @Override
    public AccountSearchResult getCustomerAccounts(String customerNo, int page, int size) {

        AccountSearchResult result = accountQueryPort.search(
                new SearchAccountsQuery(null, customerNo, null, null, null, null, page, size));

        // A customer without accounts gets an empty page; an unknown customer gets 404.
        if (result.totalElements() == 0 && !accountQueryPort.customerExists(customerNo)) {
            throw new CustomerNotFoundException();
        }

        return result;
    }
}
