package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.customer.application.dto.CustomerProfile;
import com.trendy.customer.customer.application.exception.CustomerNotFoundException;
import com.trendy.customer.customer.application.port.in.GetCustomerProfileUseCase;
import com.trendy.customer.customer.application.port.out.CustomerProfilePort;
import com.trendy.customer.customer.application.port.out.CustomerQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class GetCustomerProfileService implements GetCustomerProfileUseCase {

    private final CustomerQueryPort customerQueryPort;
    private final CustomerProfilePort customerProfilePort;

    @Override
    @Transactional(readOnly = true)
    public CustomerProfile getCustomerProfile(String customerNo) {
        return new CustomerProfile(
                customerQueryPort.findByCustomerNo(customerNo).orElseThrow(CustomerNotFoundException::new),
                customerProfilePort.findStatus(customerNo).orElseThrow(CustomerNotFoundException::new),
                customerProfilePort.findKyc(customerNo).orElse(null),
                customerProfilePort.findRelationships(customerNo),
                customerProfilePort.findPendingRequest(customerNo).orElse(null));
    }
}
