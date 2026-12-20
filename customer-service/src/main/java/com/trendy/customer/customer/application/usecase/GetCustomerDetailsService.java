package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.customer.application.dto.CustomerSummary;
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
            throw new IllegalArgumentException("Customer ID is required.");

        return customerQueryPort.findByCustomerNo(customerId.trim())
                .orElseThrow(() -> new CustomerNotFoundException());
    }
}