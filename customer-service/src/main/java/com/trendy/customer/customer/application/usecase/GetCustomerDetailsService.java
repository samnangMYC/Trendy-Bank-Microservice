package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.customer.application.dto.CustomerSummary;
import com.trendy.customer.customer.application.exception.CustomerNotFoundException;
import com.trendy.customer.customer.application.exception.CustomerServicingError;
import com.trendy.customer.customer.application.exception.CustomerServicingException;
import com.trendy.customer.customer.application.port.in.GetCustomerDetailsUseCase;
import com.trendy.customer.customer.application.port.out.CustomerQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class GetCustomerDetailsService implements GetCustomerDetailsUseCase {

    private final CustomerQueryPort customerQueryPort;

    @Override
    public CustomerSummary getCustomerDetails(String customerId) {
        if (customerId == null || customerId.isBlank())
            throw new CustomerServicingException(
                    CustomerServicingError.INVALID_REQUEST, "Customer ID is required.");

        return customerQueryPort.findByCustomerNo(customerId.trim())
                .orElseThrow(CustomerNotFoundException::new);
    }
}