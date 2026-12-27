package com.trendy.account.account.port.out;

import com.trendy.account.account.application.dto.AccountClass;
import com.trendy.account.account.application.dto.AccountClassCurrency;

import java.util.List;
import java.util.Optional;

public interface AccountClassQueryPort {

    List<AccountClass> findAll();

    Optional<AccountClass> findByCode(String classCode);

    List<AccountClassCurrency> findCurrencies(String classCode);
}
