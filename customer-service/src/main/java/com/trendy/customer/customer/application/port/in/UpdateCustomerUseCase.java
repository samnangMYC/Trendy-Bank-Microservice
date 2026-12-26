package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.customer.application.dto.CustomerUpdateResult;
import com.trendy.customer.customer.application.dto.UpdateCustomerCommand;

public interface UpdateCustomerUseCase {
    CustomerUpdateResult updateCustomer(UpdateCustomerCommand command);
}
