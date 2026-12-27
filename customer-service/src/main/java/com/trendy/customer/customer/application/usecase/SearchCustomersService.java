package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerSummary;
import com.trendy.customer.customer.application.dto.SearchCustomersQuery;
import com.trendy.customer.customer.application.exception.CustomerServicingError;
import com.trendy.customer.customer.application.exception.CustomerServicingException;
import com.trendy.customer.customer.application.port.in.SearchCustomersUseCase;
import com.trendy.customer.customer.application.port.out.CustomerQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.Locale;

@Service
@RequiredArgsConstructor
public class SearchCustomersService implements SearchCustomersUseCase {

    private final CustomerQueryPort customerQueryPort;

    @Override
    public PageResult<CustomerSummary> search(SearchCustomersQuery query) {

        if (query.page() < 0)
            throw new CustomerServicingException(
                    CustomerServicingError.INVALID_REQUEST, "Page cannot be negative.");

        if (query.size() < 1 || query.size() > 100)
            throw new CustomerServicingException(
                    CustomerServicingError.INVALID_REQUEST, "Page size must be between 1 and 100.");

        SearchCustomersQuery normalized = new SearchCustomersQuery(
                clean(query.search()),
                upper(query.customerType()),
                upper(query.customerCategory()),
                upper(query.localBranch()),
                query.page(),
                query.size()
        );

        return customerQueryPort.search(normalized);
    }

    private String clean(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private String upper(String value) {
        String result = clean(value);
        return result == null ? null : result.toUpperCase(Locale.ROOT);
    }
}
