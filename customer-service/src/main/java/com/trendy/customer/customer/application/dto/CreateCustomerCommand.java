package com.trendy.customer.customer.application.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * Input model for CUS-001. The nested records keep personal, professional,
 * and corporate fields grouped while preserving the package's full parameter list.
 */
public record CreateCustomerCommand(
        @NotBlank String customerNo,
        @NotBlank String customerType,
        String customerCategory,
        @NotBlank String customerName1,
        String shortName,
        @NotBlank String localBranch,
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
        @Valid PersonalDetails personal,
        @Valid ProfessionalDetails professional,
        @Valid CorporateDetails corporate
) {
    public record PersonalDetails(
            String firstName,
            String middleName,
            String lastName,
            String sex,
            LocalDate dateOfBirth,
            String placeOfBirth,
            String birthCountry,
            String passportNo,
            LocalDate pptIssDate,
            LocalDate pptExpDate,
            String nationalId,
            String maritalStatus,
            @Email String email,
            String mobileNumber,
            String mobIsdNo
    ) { }

    public record ProfessionalDetails(
            String employer,
            String employmentStatus,
            BigDecimal employmentTenure,
            String designation,
            String prevEmployer,
            String prevDesignation,
            BigDecimal salary,
            String salaryFreq,
            String ccyPersIncexp
    ) { }

    public record CorporateDetails(
            String companyType,
            String businessNature,
            String groupName,
            BigDecimal employeeNumber,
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
    ) { }
}
