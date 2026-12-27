package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountServiceRequest;
import com.trendy.account.account.application.dto.SubmitClosureCommand;

public interface SubmitAccountClosureUseCase {
    AccountServiceRequest submitClosure(SubmitClosureCommand command);
}
