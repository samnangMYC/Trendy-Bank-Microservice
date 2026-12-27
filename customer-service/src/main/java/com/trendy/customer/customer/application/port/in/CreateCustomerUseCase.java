package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.customer.application.dto.CreateCustomerCommand;
import com.trendy.customer.customer.application.dto.CustomerRegistrationResult;

public interface CreateCustomerUseCase {
    CustomerRegistrationResult createCustomer(CreateCustomerCommand command);
}
