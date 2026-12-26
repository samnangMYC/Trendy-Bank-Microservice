package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.customer.application.dto.CustomerProfile;

public interface GetCustomerProfileUseCase {
    CustomerProfile getCustomerProfile(String customerNo);
}
