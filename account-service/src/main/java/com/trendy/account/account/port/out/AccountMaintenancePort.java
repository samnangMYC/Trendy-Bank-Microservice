package com.trendy.account.account.port.out;

import com.trendy.account.account.application.dto.AccountCreationResult;
import com.trendy.account.account.application.dto.CreateAccountCommand;

public interface AccountMaintenancePort {
    AccountCreationResult openAccount(CreateAccountCommand command);
}