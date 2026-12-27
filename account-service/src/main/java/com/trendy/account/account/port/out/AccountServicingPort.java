package com.trendy.account.account.port.out;

import com.trendy.account.account.application.dto.SubmitClosureCommand;
import com.trendy.account.account.application.dto.SubmitStatusActionCommand;

/** Both methods need the branch code and return the request reference. */
public interface AccountServicingPort {

    String submitStatusAction(SubmitStatusActionCommand command);

    String submitClosure(SubmitClosureCommand command);
}
