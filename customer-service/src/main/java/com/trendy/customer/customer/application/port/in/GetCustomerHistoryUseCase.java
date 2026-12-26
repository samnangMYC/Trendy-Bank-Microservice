package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerChange;

public interface GetCustomerHistoryUseCase {
    PageResult<CustomerChange> getCustomerHistory(String customerNo, int page, int size);
}
