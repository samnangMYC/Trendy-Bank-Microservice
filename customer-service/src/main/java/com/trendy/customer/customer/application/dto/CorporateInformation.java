package com.trendy.customer.customer.application.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

public record CorporateInformation(
        String companyType,
        String businessNature,
        String groupName,
        Integer employeeNumber,
        BigDecimal annualTurnover,
        String parentCmpnyCountry,
        String othrCompanyType,
        String incorporationNo,
        LocalDate incorporationDate,
        String incorporationCountry,
        String registeredAddress1,
        String registeredAddress2,
        String registeredAddress3,
        String registeredAddress4,
        String kycComments,
        LocalDate kycNxtReviewDate
) {
}
