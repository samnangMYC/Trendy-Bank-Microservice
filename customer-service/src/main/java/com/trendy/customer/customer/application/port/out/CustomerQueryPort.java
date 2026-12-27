package com.trendy.customer.customer.application.port.out;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerSummary;
import com.trendy.customer.customer.application.dto.SearchCustomersQuery;

import java.util.Optional;

public interface CustomerQueryPort {

    /** @param query blank filters are already null, the others trimmed and in upper case */
    PageResult<CustomerSummary> search(SearchCustomersQuery query);

    Optional<CustomerSummary> findByCustomerNo(String customerNo);

    boolean existsByCustomerNo(String customerNo);
}
