package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountDetails;

public interface GetAccountDetailsUseCase {
    /** @param branchCode optional; needed only if several branches use the account number */
    AccountDetails getAccountDetails(String accountNo, String branchCode);
}
