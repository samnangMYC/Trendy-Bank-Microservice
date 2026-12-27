package com.trendy.account.account.usecase;

import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.SearchAccountsQuery;
import com.trendy.account.account.port.in.SearchAccountsUseCase;
import com.trendy.account.account.port.out.AccountQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class SearchAccountsService implements SearchAccountsUseCase {

    private final AccountQueryPort accountQueryPort;

    @Override
    public AccountSearchResult searchAccounts(SearchAccountsQuery query) {
        return accountQueryPort.search(query);
    }
}
