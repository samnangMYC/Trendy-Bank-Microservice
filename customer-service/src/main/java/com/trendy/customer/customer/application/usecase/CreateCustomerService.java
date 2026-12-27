package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.customer.application.dto.CreateCustomerCommand;
import com.trendy.customer.customer.application.dto.CustomerRegistrationResult;
import com.trendy.customer.customer.application.port.in.CreateCustomerUseCase;
import com.trendy.customer.customer.application.port.out.CustomerMaintenancePort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class CreateCustomerService implements CreateCustomerUseCase {
    private final CustomerMaintenancePort customerMaintenancePort;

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
