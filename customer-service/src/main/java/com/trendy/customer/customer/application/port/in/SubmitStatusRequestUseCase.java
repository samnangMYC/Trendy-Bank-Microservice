package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.customer.application.dto.CustomerServiceRequest;
import com.trendy.customer.customer.application.dto.SubmitStatusRequestCommand;

public interface SubmitStatusRequestUseCase {
    CustomerServiceRequest submitStatusRequest(SubmitStatusRequestCommand command);
}
