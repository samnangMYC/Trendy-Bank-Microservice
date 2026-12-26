package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountSearchResult;

public interface GetCustomerAccountsUseCase {
    AccountSearchResult getCustomerAccounts(String customerNo, int page, int size);
}
