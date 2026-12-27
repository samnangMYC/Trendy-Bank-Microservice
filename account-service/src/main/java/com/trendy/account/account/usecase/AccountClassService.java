package com.trendy.account.account.usecase;

import com.trendy.account.account.application.dto.AccountClass;
import com.trendy.account.account.application.dto.AccountClassDetails;
import com.trendy.account.account.exception.AccountClassNotFoundException;
import com.trendy.account.account.port.in.GetAccountClassUseCase;
import com.trendy.account.account.port.in.ListAccountClassesUseCase;
import com.trendy.account.account.port.out.AccountClassQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
@RequiredArgsConstructor
public class AccountClassService implements ListAccountClassesUseCase, GetAccountClassUseCase {

    private final AccountClassQueryPort accountClassQueryPort;

    @Override
    public List<AccountClass> listAccountClasses() {
        return accountClassQueryPort.findAll();
    }

    @Override
    public AccountClassDetails getAccountClass(String classCode) {

        AccountClass accountClass = accountClassQueryPort.findByCode(classCode)
                .orElseThrow(AccountClassNotFoundException::new);

        return new AccountClassDetails(
                accountClass, accountClassQueryPort.findCurrencies(classCode));
    }
}
