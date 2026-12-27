package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerSummary;
import com.trendy.customer.customer.application.dto.SearchCustomersQuery;

public interface SearchCustomersUseCase {
    PageResult<CustomerSummary> search(SearchCustomersQuery query);
}
