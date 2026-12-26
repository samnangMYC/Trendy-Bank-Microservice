package com.trendy.customer.customer.application.port.out;

import com.trendy.customer.customer.application.dto.DuplicateCheckQuery;
import com.trendy.customer.customer.application.dto.DuplicateMatch;

import java.util.List;

public interface DuplicateCustomerPort {

    /**
     * Finds customers matching at least one criterion, strongest match first.
     *
     * @param query values are already normalized; at least one criterion is usable
     */
    List<DuplicateMatch> findDuplicates(DuplicateCheckQuery query);
}
