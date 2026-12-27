package com.trendy.account.account.usecase;

import com.trendy.account.account.application.dto.AccountServiceRequest;
import com.trendy.account.account.application.dto.SubmitClosureCommand;
import com.trendy.account.account.application.dto.SubmitStatusActionCommand;
import com.trendy.account.account.port.in.GetAccountDetailsUseCase;
import com.trendy.account.account.port.in.SubmitAccountClosureUseCase;
import com.trendy.account.account.port.in.SubmitStatusActionUseCase;
import com.trendy.account.account.port.out.AccountServicingPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class AccountServicingService
        implements SubmitStatusActionUseCase, SubmitAccountClosureUseCase {

    private final GetAccountDetailsUseCase getAccountDetailsUseCase;
    private final AccountServicingPort accountServicingPort;

    @Override
    public AccountServiceRequest submitStatusAction(SubmitStatusActionCommand command) {

        String branchCode = resolveBranch(command.accountNo(), command.branchCode());
        String requestRefNo =
                accountServicingPort.submitStatusAction(command.withBranchCode(branchCode));

        return AccountServiceRequest.pending(
                requestRefNo, command.accountNo(), branchCode, command.action().name());
    }

    @Override
    public AccountServiceRequest submitClosure(SubmitClosureCommand command) {

        String branchCode = resolveBranch(command.accountNo(), command.branchCode());
        String requestRefNo =
                accountServicingPort.submitClosure(command.withBranchCode(branchCode));

        return AccountServiceRequest.pending(
                requestRefNo, command.accountNo(), branchCode, "CLOSE");
    }

    // Fails if the account is unknown, or if several branches match and none was given.
    private String resolveBranch(String accountNo, String branchCode) {
        return getAccountDetailsUseCase.getAccountDetails(accountNo, branchCode).branchCode();
    }
}
