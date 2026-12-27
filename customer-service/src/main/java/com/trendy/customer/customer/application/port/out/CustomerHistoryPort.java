package com.trendy.customer.customer.application.port.out;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerChange;

public interface CustomerHistoryPort {

    /** Newest change first. */
    PageResult<CustomerChange> findHistory(String customerNo, int page, int size);
}
