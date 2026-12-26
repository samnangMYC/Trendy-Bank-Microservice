package com.trendy.account.account.usecase;

import com.trendy.account.account.application.dto.AccountBalance;
import com.trendy.account.account.application.dto.AccountDetails;
import com.trendy.account.account.exception.AccountNotFoundException;
import com.trendy.account.account.exception.AmbiguousAccountException;
import com.trendy.account.account.port.in.GetAccountBalanceUseCase;
import com.trendy.account.account.port.in.GetAccountDetailsUseCase;
import com.trendy.account.account.port.out.AccountQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
@RequiredArgsConstructor
public class GetAccountService implements GetAccountDetailsUseCase, GetAccountBalanceUseCase {

    private final AccountQueryPort accountQueryPort;

    @Override
    public AccountDetails getAccountDetails(String accountNo, String branchCode) {
        return requireSingle(accountQueryPort.findDetails(accountNo, branchCode));
    }

    @Override
    public AccountBalance getAccountBalance(String accountNo, String branchCode) {
        return requireSingle(accountQueryPort.findBalances(accountNo, branchCode));
    }

    // Never guess between branches: that could expose another customer's account.
    private static <T> T requireSingle(List<T> matches) {
        if (matches.isEmpty()) {
            throw new AccountNotFoundException();
        }
        if (matches.size() > 1) {
            throw new AmbiguousAccountException();
        }
        return matches.getFirst();
    }
}
