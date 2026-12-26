package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.customer.application.dto.CustomerUpdateResult;
import com.trendy.customer.customer.application.dto.UpdateCustomerCommand;
import com.trendy.customer.customer.application.exception.CustomerServicingError;
import com.trendy.customer.customer.application.exception.CustomerServicingException;
import com.trendy.customer.customer.application.port.in.UpdateCustomerUseCase;
import com.trendy.customer.customer.application.port.out.CustomerServicingPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class UpdateCustomerService implements UpdateCustomerUseCase {

    private final CustomerServicingPort customerServicingPort;

    @Override
    @Transactional
    public CustomerUpdateResult updateCustomer(UpdateCustomerCommand command) {
        if (command.changes().isEmpty()) {
            throw new CustomerServicingException(
                    CustomerServicingError.NOTHING_TO_CHANGE, "Send at least one field to change.");
        }
        return customerServicingPort.updateCustomer(command);
    }
}
