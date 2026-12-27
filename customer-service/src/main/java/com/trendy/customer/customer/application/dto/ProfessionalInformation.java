package com.trendy.customer.customer.application.dto;

import java.math.BigDecimal;

public record ProfessionalInformation(
        String employer,
        String employmentStatus,
        Integer employmentTenure,
        String designation,
        String prevEmployer,
        String prevDesignation,
        BigDecimal salary,
        String salaryFreq,
        String ccyPersIncexp
) {
}
