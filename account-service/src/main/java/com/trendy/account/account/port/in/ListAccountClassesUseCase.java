package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountClass;

import java.util.List;

public interface ListAccountClassesUseCase {
    List<AccountClass> listAccountClasses();
}
