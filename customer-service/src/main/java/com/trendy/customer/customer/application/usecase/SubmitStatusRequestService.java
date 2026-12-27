package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.customer.application.dto.CustomerServiceRequest;
import com.trendy.customer.customer.application.dto.SubmitStatusRequestCommand;
import com.trendy.customer.customer.application.port.in.SubmitStatusRequestUseCase;
import com.trendy.customer.customer.application.port.out.CustomerServicingPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class SubmitStatusRequestService implements SubmitStatusRequestUseCase {

    private final CustomerServicingPort customerServicingPort;

    @Override
    @Transactional
    public CustomerServiceRequest submitStatusRequest(SubmitStatusRequestCommand command) {
        String requestRefNo = customerServicingPort.submitStatusRequest(command);
        return CustomerServiceRequest.pending(requestRefNo, command.customerNo(), command.action());
    }
}
