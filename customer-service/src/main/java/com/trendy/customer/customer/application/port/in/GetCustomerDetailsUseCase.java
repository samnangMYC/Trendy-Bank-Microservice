package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.customer.application.dto.CustomerSummary;

public interface GetCustomerDetailsUseCase {
    CustomerSummary getCustomerDetails(String customerId);
}