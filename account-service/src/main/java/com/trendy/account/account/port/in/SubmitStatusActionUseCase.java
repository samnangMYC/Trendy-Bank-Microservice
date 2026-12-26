package com.trendy.account.account.port.in;

import com.trendy.account.account.application.dto.AccountServiceRequest;
import com.trendy.account.account.application.dto.SubmitStatusActionCommand;

public interface SubmitStatusActionUseCase {
    AccountServiceRequest submitStatusAction(SubmitStatusActionCommand command);
}
