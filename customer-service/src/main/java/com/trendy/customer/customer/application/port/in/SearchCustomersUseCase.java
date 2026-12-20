package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.customer.application.dto.CustomerSearchResult;
import com.trendy.customer.customer.application.dto.SearchCustomersQuery;

public interface SearchCustomersUseCase {
    CustomerSearchResult search(SearchCustomersQuery query);
}
