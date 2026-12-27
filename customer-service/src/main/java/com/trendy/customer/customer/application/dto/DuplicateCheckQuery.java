package com.trendy.customer.customer.application.dto;

import java.time.LocalDate;

/** Every value is optional, but at least one criterion must result from them. */
public record DuplicateCheckQuery(
        String name,
        LocalDate dateOfBirth,
        String nationalId,
        String passportNo,
        String uniqueIdValue,
        String incorporationNo,
        String mobileNumber,
        String email
) { }
