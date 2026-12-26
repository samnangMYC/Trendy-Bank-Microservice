package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountBalance;

public interface GetAccountBalanceUseCase {
    /** @param branchCode optional; needed only if several branches use the account number */
    AccountBalance getAccountBalance(String accountNo, String branchCode);
}
