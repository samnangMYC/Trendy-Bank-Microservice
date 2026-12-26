package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.customer.application.dto.CustomerField;
import com.trendy.customer.customer.application.dto.UpdateCustomerCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.EnumMap;
import java.util.Map;
import java.util.Optional;

/**
 * Body of CUS-004. A field left out stays unchanged; an explicit null clears it.
 * That is why every field is an Optional: null means left out, empty means cleared.
 * This is a class, not a record, because Jackson passes an empty Optional to a record for both.
 */
@Schema(example = """
        {
          "modNo": 1,
          "makerId": "LABMAKER",
          "addressLine1": "Norodom Boulevard",
          "personal": {
            "mobileNumber": "012345678"
          }
        }""")
@Getter
@Setter
public class UpdateCustomerRequest {

    // Countries, nationalities and languages
    private static final String CODE = "[A-Z]{2,3}";
    private static final String CODE_MESSAGE = "must be a 2 or 3 letter uppercase code";

    // The version the client read, from GET /customers/{customerId}/profile
    @NotNull
    private Integer modNo;

    @NotBlank
    @Size(max = 12)
    private String makerId;

    @Schema(requiredMode = Schema.RequiredMode.NOT_REQUIRED)
    private Optional<@NotBlank @Size(max = 10) String> customerCategory;
    @Schema(requiredMode = Schema.RequiredMode.NOT_REQUIRED)
    private Optional<@NotBlank @Size(max = 105) String> customerName1;
    private Optional<@Size(max = 105) String> customerName2;
    private Optional<@Size(max = 255) String> fullName;
    @Schema(requiredMode = Schema.RequiredMode.NOT_REQUIRED)
    private Optional<@NotBlank @Size(max = 20) String> shortName;
    private Optional<@Size(max = 20) String> shortName2;
    private Optional<@Size(max = 105) String> addressLine1;
    private Optional<@Size(max = 105) String> addressLine2;
    private Optional<@Size(max = 105) String> addressLine3;
    private Optional<@Size(max = 105) String> addressLine4;
    private Optional<@Pattern(regexp = CODE, message = CODE_MESSAGE) String> country;
    private Optional<@Pattern(regexp = CODE, message = CODE_MESSAGE) String> nationality;
    private Optional<@Pattern(regexp = CODE, message = CODE_MESSAGE) String> language;
    private Optional<@Size(max = 15) String> pincode;
    private Optional<@Size(max = 10) String> custGroup;
    private Optional<@Size(max = 30) String> uniqueIdName;
    private Optional<@Size(max = 50) String> uniqueIdValue;

    @Valid
    private Personal personal;

    @Valid
    private Professional professional;

    @Valid
    private Corporate corporate;

    @Getter
    @Setter
    public static class Personal {
        private Optional<@Size(max = 105) String> firstName;
        private Optional<@Size(max = 105) String> middleName;
        private Optional<@Size(max = 105) String> lastName;
        private Optional<@Pattern(regexp = "[MFO]", message = "must be M, F or O") String> sex;
        private Optional<@Past LocalDate> dateOfBirth;
        private Optional<@Size(max = 105) String> placeOfBirth;
        private Optional<@Pattern(regexp = CODE, message = CODE_MESSAGE) String> birthCountry;
        private Optional<@Size(max = 30) String> passportNo;
        private Optional<LocalDate> pptIssDate;
        private Optional<LocalDate> pptExpDate;
        private Optional<@Size(max = 30) String> nationalId;
        private Optional<@Size(max = 1) String> maritalStatus;
        private Optional<@Email @Size(max = 254) String> email;
        private Optional<@Size(max = 20) String> mobileNumber;
        private Optional<@Size(max = 5) String> mobIsdNo;
    }

    @Getter
    @Setter
    public static class Professional {
        private Optional<@Size(max = 105) String> employer;
        private Optional<@Size(max = 10) String> employmentStatus;
        private Optional<@Min(0) @Max(9999) Integer> employmentTenure;
        private Optional<@Size(max = 105) String> designation;
        private Optional<@Size(max = 105) String> prevEmployer;
        private Optional<@Size(max = 105) String> prevDesignation;
        private Optional<@DecimalMin("0") BigDecimal> salary;
        private Optional<@Size(max = 10) String> salaryFreq;
        private Optional<@Pattern(regexp = "[A-Z]{3}", message = "must be a 3-letter uppercase code") String> ccyPersIncexp;
    }

    @Getter
    @Setter
    public static class Corporate {
        private Optional<@Size(max = 10) String> companyType;
        private Optional<@Size(max = 30) String> businessNature;
        private Optional<@Size(max = 105) String> groupName;
        private Optional<@Min(0) Integer> employeeNumber;
        private Optional<@DecimalMin("0") BigDecimal> annualTurnover;
        private Optional<@Pattern(regexp = CODE, message = CODE_MESSAGE) String> parentCmpnyCountry;
        private Optional<@Size(max = 105) String> othrCompanyType;
        private Optional<@Size(max = 50) String> incorporationNo;
        private Optional<LocalDate> incorporationDate;
        private Optional<@Pattern(regexp = CODE, message = CODE_MESSAGE) String> incorporationCountry;
        private Optional<@Size(max = 105) String> registeredAddress1;
        private Optional<@Size(max = 105) String> registeredAddress2;
        private Optional<@Size(max = 105) String> registeredAddress3;
        private Optional<@Size(max = 105) String> registeredAddress4;
    }

    public UpdateCustomerCommand toCommand(String customerNo) {
        Map<CustomerField, String> changes = new EnumMap<>(CustomerField.class);

        put(changes, CustomerField.CUSTOMER_CATEGORY, customerCategory);
        put(changes, CustomerField.CUSTOMER_NAME1, customerName1);
        put(changes, CustomerField.CUSTOMER_NAME2, customerName2);
        put(changes, CustomerField.FULL_NAME, fullName);
        put(changes, CustomerField.SHORT_NAME, shortName);
        put(changes, CustomerField.SHORT_NAME2, shortName2);
        put(changes, CustomerField.ADDRESS_LINE1, addressLine1);
        put(changes, CustomerField.ADDRESS_LINE2, addressLine2);
        put(changes, CustomerField.ADDRESS_LINE3, addressLine3);
        put(changes, CustomerField.ADDRESS_LINE4, addressLine4);
        put(changes, CustomerField.COUNTRY, country);
        put(changes, CustomerField.NATIONALITY, nationality);
        put(changes, CustomerField.LANGUAGE, language);
        put(changes, CustomerField.PINCODE, pincode);
        put(changes, CustomerField.CUST_GROUP, custGroup);
        put(changes, CustomerField.UNIQUE_ID_NAME, uniqueIdName);
        put(changes, CustomerField.UNIQUE_ID_VALUE, uniqueIdValue);

        if (personal != null) {
            put(changes, CustomerField.FIRST_NAME, personal.firstName);
            put(changes, CustomerField.MIDDLE_NAME, personal.middleName);
            put(changes, CustomerField.LAST_NAME, personal.lastName);
            put(changes, CustomerField.SEX, personal.sex);
            put(changes, CustomerField.DATE_OF_BIRTH, personal.dateOfBirth);
            put(changes, CustomerField.PLACE_OF_BIRTH, personal.placeOfBirth);
            put(changes, CustomerField.BIRTH_COUNTRY, personal.birthCountry);
            put(changes, CustomerField.PASSPORT_NO, personal.passportNo);
            put(changes, CustomerField.PPT_ISS_DATE, personal.pptIssDate);
            put(changes, CustomerField.PPT_EXP_DATE, personal.pptExpDate);
            put(changes, CustomerField.P_NATIONAL_ID, personal.nationalId);
            put(changes, CustomerField.MARITAL_STATUS, personal.maritalStatus);
            put(changes, CustomerField.E_MAIL, personal.email);
            put(changes, CustomerField.MOBILE_NUMBER, personal.mobileNumber);
            put(changes, CustomerField.MOB_ISD_NO, personal.mobIsdNo);
        }
        if (professional != null) {
            put(changes, CustomerField.EMPLOYER, professional.employer);
            put(changes, CustomerField.EMPLOYMENT_STATUS, professional.employmentStatus);
            put(changes, CustomerField.EMPLOYMENT_TENURE, professional.employmentTenure);
            put(changes, CustomerField.DESIGNATION, professional.designation);
            put(changes, CustomerField.PREV_EMPLOYER, professional.prevEmployer);
            put(changes, CustomerField.PREV_DESIGNATION, professional.prevDesignation);
            put(changes, CustomerField.SALARY, professional.salary);
            put(changes, CustomerField.SALARY_FREQ, professional.salaryFreq);
            put(changes, CustomerField.CCY_PERS_INCEXP, professional.ccyPersIncexp);
        }
        if (corporate != null) {
            put(changes, CustomerField.COMPANY_TYPE, corporate.companyType);
            put(changes, CustomerField.BUSINESS_NATURE, corporate.businessNature);
            put(changes, CustomerField.GROUP_NAME, corporate.groupName);
            put(changes, CustomerField.EMPLOYEE_NUMBER, corporate.employeeNumber);
            put(changes, CustomerField.ANNUAL_TURNOVER, corporate.annualTurnover);
            put(changes, CustomerField.PARENT_CMPNY_COUNTRY, corporate.parentCmpnyCountry);
            put(changes, CustomerField.OTHR_COMPANY_TYPE, corporate.othrCompanyType);
            put(changes, CustomerField.INCORPORATION_NO, corporate.incorporationNo);
            put(changes, CustomerField.INCORPORATION_DATE, corporate.incorporationDate);
            put(changes, CustomerField.INCORPORATION_COUNTRY, corporate.incorporationCountry);
            put(changes, CustomerField.REGISTERED_ADDRESS1, corporate.registeredAddress1);
            put(changes, CustomerField.REGISTERED_ADDRESS2, corporate.registeredAddress2);
            put(changes, CustomerField.REGISTERED_ADDRESS3, corporate.registeredAddress3);
            put(changes, CustomerField.REGISTERED_ADDRESS4, corporate.registeredAddress4);
        }

        return new UpdateCustomerCommand(customerNo, modNo, makerId.trim(), changes);
    }

    private static void put(Map<CustomerField, String> changes, CustomerField field, Optional<?> value) {
        if (value != null) {
            changes.put(field, value.map(UpdateCustomerRequest::text).orElse(null));
        }
    }

    private static String text(Object value) {
        return value instanceof BigDecimal number ? number.toPlainString() : value.toString().trim();
    }
}
