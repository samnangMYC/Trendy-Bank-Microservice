package com.trendy.customer.customer.application.dto;

import java.util.Map;

/**
 * @param modNo version the client read; the update is refused if the customer changed since
 * @param changes only the fields to change; a null value clears the field
 */
public record UpdateCustomerCommand(
        String customerNo,
        int modNo,
        String makerId,
        Map<CustomerField, String> changes
) { }
