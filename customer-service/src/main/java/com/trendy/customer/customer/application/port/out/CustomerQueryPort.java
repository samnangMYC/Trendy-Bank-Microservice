package com.trendy.customer.customer.application.port.out;

import com.trendy.customer.customer.application.dto.CustomerSearchResult;
import com.trendy.customer.customer.application.dto.CustomerSummary;
import com.trendy.customer.customer.application.dto.SearchCustomersQuery;

import java.util.Optional;

public interface CustomerQueryPort {
    CustomerSearchResult search(SearchCustomersQuery query);
    Optional<CustomerSummary> findByCustomerNo(String customerNo);
}
