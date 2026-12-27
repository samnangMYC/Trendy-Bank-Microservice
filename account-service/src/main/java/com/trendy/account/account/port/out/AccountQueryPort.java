package com.trendy.account.account.port.out;

import com.trendy.account.account.application.dto.AccountBalance;
import com.trendy.account.account.application.dto.AccountDetails;
import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.SearchAccountsQuery;

import java.util.List;

public interface AccountQueryPort {

    AccountSearchResult search(SearchAccountsQuery query);

    // An account number is unique only within a branch, so these return every match.
    // A null branchCode matches all branches.
    List<AccountDetails> findDetails(String accountNo, String branchCode);

    List<AccountBalance> findBalances(String accountNo, String branchCode);

    boolean customerExists(String customerNo);
}
