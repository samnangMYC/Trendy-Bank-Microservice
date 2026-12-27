package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountClassDetails;

public interface GetAccountClassUseCase {
    AccountClassDetails getAccountClass(String classCode);
}
