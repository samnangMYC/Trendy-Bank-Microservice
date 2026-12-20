package com.trendy.customer.customer.application.dto;

public record CustomerSummary(
        // Common CIF Information
        String customerNo,
        String customerType,
        String customerCategory,
        String customerName1,
        String shortName,
        String localBranch,
        String customerName2,
        String fullName,
        String shortName2,
        String addressLine1,
        String addressLine2,
        String addressLine3,
        String addressLine4,
        String country,
        String nationality,
        String language,
        String pincode,
        String accessGroup,
        String custClassification,
        String custGroup,
        String kycDetails,
        String kycRefNo,
        String uniqueIdName,
        String uniqueIdValue,

        // Customer Information
        PersonalInformation personal,
        ProfessionalInformation professional,
        CorporateInformation corporate
) {
}
