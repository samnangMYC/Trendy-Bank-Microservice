package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerChange;
import com.trendy.customer.customer.application.exception.CustomerNotFoundException;
import com.trendy.customer.customer.application.port.in.GetCustomerHistoryUseCase;
import com.trendy.customer.customer.application.port.out.CustomerHistoryPort;
import com.trendy.customer.customer.application.port.out.CustomerQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class GetCustomerHistoryService implements GetCustomerHistoryUseCase {

    private final CustomerQueryPort customerQueryPort;
    private final CustomerHistoryPort customerHistoryPort;

    @Override
    public PageResult<CustomerChange> getCustomerHistory(String customerNo, int page, int size) {

        PageResult<CustomerChange> result = customerHistoryPort.findHistory(customerNo, page, size);

        // A customer without changes gets an empty page; an unknown customer gets 404.
        if (result.totalElements() == 0 && !customerQueryPort.existsByCustomerNo(customerNo)) {
            throw new CustomerNotFoundException();
        }
        return result;
    }
}
