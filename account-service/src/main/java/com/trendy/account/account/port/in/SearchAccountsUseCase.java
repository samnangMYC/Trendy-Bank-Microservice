package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.SearchAccountsQuery;

public interface SearchAccountsUseCase {
    AccountSearchResult searchAccounts(SearchAccountsQuery query);
}
