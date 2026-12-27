package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountCreationResult;
import com.trendy.account.account.application.dto.CreateAccountCommand;

public interface CreateAccountUseCase {
    AccountCreationResult createAccount(CreateAccountCommand command);
}