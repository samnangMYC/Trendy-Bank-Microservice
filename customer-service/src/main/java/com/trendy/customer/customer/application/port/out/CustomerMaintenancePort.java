package com.trendy.customer.customer.application.port.out;

import com.trendy.customer.customer.application.dto.CreateCustomerCommand;

public interface CustomerMaintenancePort {
    void createCustomer(CreateCustomerCommand command);
}
