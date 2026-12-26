package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.customer.application.dto.CreateCustomerCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;

import java.math.BigDecimal;
import java.time.LocalDate;

/** Body of CUS-001. */
@Schema(example = """
        {
          "customerNo": "000000999",
          "customerType": "I",
          "customerCategory": "RETAIL",
          "customerName1": "SOPHEA CHAN",
          "shortName": "SOPHEA CHAN",
          "localBranch": "001",
          "country": "KHM",
          "language": "ENG",
          "personal": {
            "firstName": "SOPHEA",
            "lastName": "CHAN",
            "sex": "F",
            "dateOfBirth": "1995-03-20",
            "mobileNumber": "012345678",
            "mobIsdNo": "855"
          }
        }""")
public record CreateCustomerRequest(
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
    public CreateCustomerCommand toCommand() {
        return new CreateCustomerCommand(
                customerNo, customerType, customerCategory, customerName1, shortName, localBranch,
                customerName2, fullName, shortName2, addressLine1, addressLine2, addressLine3,
                addressLine4, country, nationality, language, pincode, accessGroup, custClassification,
                custGroup, kycDetails, kycRefNo, uniqueIdName, uniqueIdValue,
                personal == null ? null : personal.toCommand(),
                professional == null ? null : professional.toCommand(),
                corporate == null ? null : corporate.toCommand());
    }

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
    ) {
        CreateCustomerCommand.PersonalDetails toCommand() {
            return new CreateCustomerCommand.PersonalDetails(
                    firstName, middleName, lastName, sex, dateOfBirth, placeOfBirth, birthCountry,
                    passportNo, pptIssDate, pptExpDate, nationalId, maritalStatus, email, mobileNumber,
                    mobIsdNo);
        }
    }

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
    ) {
        CreateCustomerCommand.ProfessionalDetails toCommand() {
            return new CreateCustomerCommand.ProfessionalDetails(
                    employer, employmentStatus, employmentTenure, designation, prevEmployer,
                    prevDesignation, salary, salaryFreq, ccyPersIncexp);
        }
    }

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
    ) {
        CreateCustomerCommand.CorporateDetails toCommand() {
            return new CreateCustomerCommand.CorporateDetails(
                    companyType, businessNature, groupName, employeeNumber, annualTurnover,
                    parentCmpnyCountry, othrCompanyType, incorporationNo, incorporationDate,
                    incorporationCountry, registeredAddress1, registeredAddress2, registeredAddress3,
                    registeredAddress4, kycComments, kycNxtReviewDate);
        }
    }
}
