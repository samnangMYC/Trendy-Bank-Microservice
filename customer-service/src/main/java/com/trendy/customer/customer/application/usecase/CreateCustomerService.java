package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.customer.application.dto.CreateCustomerCommand;
import com.trendy.customer.customer.application.dto.CustomerRegistrationResult;
import com.trendy.customer.customer.application.port.in.CreateCustomerUseCase;
import com.trendy.customer.customer.application.port.out.CustomerMaintenancePort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CreateCustomerService implements CreateCustomerUseCase {
    private final CustomerMaintenancePort customerMaintenancePort;

    public CreateCustomerService(CustomerMaintenancePort customerMaintenancePort) {
        this.customerMaintenancePort = customerMaintenancePort;
    }

    @Override
    @Transactional
    public CustomerRegistrationResult createCustomer(CreateCustomerCommand command) {
        customerMaintenancePort.createCustomer(command);
        return new CustomerRegistrationResult(
                command.customerNo(),
                "CREATED",
                "Customer registration completed successfully."
        );
    }
}
