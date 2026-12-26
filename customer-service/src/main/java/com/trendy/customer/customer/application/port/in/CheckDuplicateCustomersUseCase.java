package com.trendy.customer.customer.application.port.in;

import com.trendy.customer.customer.application.dto.DuplicateCheckQuery;
import com.trendy.customer.customer.application.dto.DuplicateCheckResult;

public interface CheckDuplicateCustomersUseCase {
    DuplicateCheckResult checkDuplicates(DuplicateCheckQuery query);
}
