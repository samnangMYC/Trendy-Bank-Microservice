package com.trendy.account.account.usecase;


import com.trendy.account.account.application.dto.AccountCreationResult;
import com.trendy.account.account.application.dto.CreateAccountCommand;
import com.trendy.account.account.port.in.CreateAccountUseCase;
import com.trendy.account.account.port.out.AccountMaintenancePort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class CreateAccountService implements CreateAccountUseCase {

    private final AccountMaintenancePort accountMaintenancePort;

    @Override
    public AccountCreationResult createAccount(CreateAccountCommand command) {
        return accountMaintenancePort.openAccount(command);
    }
}