package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.customer.application.dto.CreateCustomerCommand;
import com.trendy.customer.customer.application.dto.CreateCustomerCommand.CorporateDetails;
import com.trendy.customer.customer.application.dto.CreateCustomerCommand.PersonalDetails;
import com.trendy.customer.customer.application.dto.CreateCustomerCommand.ProfessionalDetails;
import com.trendy.customer.customer.application.port.out.CustomerMaintenancePort;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.simple.SimpleJdbcCall;
import org.springframework.stereotype.Repository;

import java.sql.Date;
import java.time.LocalDate;
import java.util.function.Function;

@Repository
public class OracleCustomerMaintenanceAdapter implements CustomerMaintenancePort {
    private final SimpleJdbcCall createCustomerProcedure;

    public OracleCustomerMaintenanceAdapter(
            @Qualifier("createCustomerProcedure") SimpleJdbcCall createCustomerProcedure
    ) {
        this.createCustomerProcedure = createCustomerProcedure;
    }

    @Override
    public void createCustomer(CreateCustomerCommand c) {
        MapSqlParameterSource params = new MapSqlParameterSource()
                // STTM_CUSTOMER
                .addValue("P_CUSTOMER_NO", c.customerNo())
                .addValue("P_CUSTOMER_TYPE", c.customerType())
                .addValue("P_CUSTOMER_CATEGORY", c.customerCategory())
                .addValue("P_CUSTOMER_NAME1", c.customerName1())
                .addValue("P_SHORT_NAME", c.shortName())
                .addValue("P_LOCAL_BRANCH", c.localBranch())
                .addValue("P_CUSTOMER_NAME2", c.customerName2())
                .addValue("P_FULL_NAME", c.fullName())
                .addValue("P_SHORT_NAME2", c.shortName2())
                .addValue("P_ADDRESS_LINE1", c.addressLine1())
                .addValue("P_ADDRESS_LINE2", c.addressLine2())
                .addValue("P_ADDRESS_LINE3", c.addressLine3())
                .addValue("P_ADDRESS_LINE4", c.addressLine4())
                .addValue("P_COUNTRY", c.country())
                .addValue("P_NATIONALITY", c.nationality())
                .addValue("P_LANGUAGE", c.language())
                .addValue("P_PINCODE", c.pincode())
                .addValue("P_ACCESS_GROUP", c.accessGroup())
                .addValue("P_CUST_CLASSIFICATION", c.custClassification())
                .addValue("P_CUST_GROUP", c.custGroup())
                .addValue("P_KYC_DETAILS", c.kycDetails())
                .addValue("P_KYC_REF_NO", c.kycRefNo())
                .addValue("P_UNIQUE_ID_NAME", c.uniqueIdName())
                .addValue("P_UNIQUE_ID_VALUE", c.uniqueIdValue());

        // STTM_CUST_PERSONAL
        new OptionalGroup<>(params, c.personal())
                .add("P_FIRST_NAME", PersonalDetails::firstName)
                .add("P_MIDDLE_NAME", PersonalDetails::middleName)
                .add("P_LAST_NAME", PersonalDetails::lastName)
                .add("P_SEX", PersonalDetails::sex)
                .add("P_DATE_OF_BIRTH", PersonalDetails::dateOfBirth)
                .add("P_PLACE_OF_BIRTH", PersonalDetails::placeOfBirth)
                .add("P_BIRTH_COUNTRY", PersonalDetails::birthCountry)
                .add("P_PASSPORT_NO", PersonalDetails::passportNo)
                .add("P_PPT_ISS_DATE", PersonalDetails::pptIssDate)
                .add("P_PPT_EXP_DATE", PersonalDetails::pptExpDate)
                .add("P_NATIONAL_ID", PersonalDetails::nationalId)
                .add("P_MARITAL_STATUS", PersonalDetails::maritalStatus)
                .add("P_EMAIL", PersonalDetails::email)
                .add("P_MOBILE_NUMBER", PersonalDetails::mobileNumber)
                .add("P_MOB_ISD_NO", PersonalDetails::mobIsdNo);

        // STTM_CUST_PROFESSIONAL
        new OptionalGroup<>(params, c.professional())
                .add("P_EMPLOYER", ProfessionalDetails::employer)
                .add("P_EMPLOYMENT_STATUS", ProfessionalDetails::employmentStatus)
                .add("P_EMPLOYMENT_TENURE", ProfessionalDetails::employmentTenure)
                .add("P_DESIGNATION", ProfessionalDetails::designation)
                .add("P_PREV_EMPLOYER", ProfessionalDetails::prevEmployer)
                .add("P_PREV_DESIGNATION", ProfessionalDetails::prevDesignation)
                .add("P_SALARY", ProfessionalDetails::salary)
                .add("P_SALARY_FREQ", ProfessionalDetails::salaryFreq)
                .add("P_CCY_PERS_INCEXP", ProfessionalDetails::ccyPersIncexp);

        // STTM_CUST_CORPORATE
        new OptionalGroup<>(params, c.corporate())
                .add("P_COMPANY_TYPE", CorporateDetails::companyType)
                .add("P_BUSINESS_NATURE", CorporateDetails::businessNature)
                .add("P_GROUP_NAME", CorporateDetails::groupName)
                .add("P_EMPLOYEE_NUMBER", CorporateDetails::employeeNumber)
                .add("P_ANNUAL_TURNOVER", CorporateDetails::annualTurnover)
                .add("P_PARENT_CMPNY_COUNTRY", CorporateDetails::parentCmpnyCountry)
                .add("P_OTHR_COMPANY_TYPE", CorporateDetails::othrCompanyType)
                .add("P_INCORPORATION_NO", CorporateDetails::incorporationNo)
                .add("P_INCORPORATION_DATE", CorporateDetails::incorporationDate)
                .add("P_INCORPORATION_COUNTRY", CorporateDetails::incorporationCountry)
                .add("P_REGISTERED_ADDRESS1", CorporateDetails::registeredAddress1)
                .add("P_REGISTERED_ADDRESS2", CorporateDetails::registeredAddress2)
                .add("P_REGISTERED_ADDRESS3", CorporateDetails::registeredAddress3)
                .add("P_REGISTERED_ADDRESS4", CorporateDetails::registeredAddress4)
                .add("P_KYC_COMMENTS", CorporateDetails::kycComments)
                .add("P_KYC_NXT_REVIEW_DATE", CorporateDetails::kycNxtReviewDate);

        // CREATE_CUSTOMER has no OUT parameters in the signature supplied.
        try {
            createCustomerProcedure.execute(params);
        } catch (DataAccessException ex) {
            throw OracleErrorTranslator.translate(ex);
        }
    }

    /** Adds a group's values, or null for each of them if the group was not sent. */
    private record OptionalGroup<T>(MapSqlParameterSource params, T group) {

        OptionalGroup<T> add(String name, Function<T, Object> getter) {
            Object value = group == null ? null : getter.apply(group);
            params.addValue(name, value instanceof LocalDate date ? Date.valueOf(date) : value);
            return this;
        }
    }
}
