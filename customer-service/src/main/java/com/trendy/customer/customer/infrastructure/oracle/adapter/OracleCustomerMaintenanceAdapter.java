package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.customer.application.dto.CreateCustomerCommand;
import com.trendy.customer.customer.application.port.out.CustomerMaintenancePort;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.simple.SimpleJdbcCall;
import org.springframework.stereotype.Repository;

import java.sql.Date;
import java.time.LocalDate;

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
        CreateCustomerCommand.PersonalDetails p = c.personal();
        CreateCustomerCommand.ProfessionalDetails w = c.professional();
        CreateCustomerCommand.CorporateDetails co = c.corporate();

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
                .addValue("P_UNIQUE_ID_VALUE", c.uniqueIdValue())

                // STTM_CUST_PERSONAL
                .addValue("P_FIRST_NAME", p == null ? null : p.firstName())
                .addValue("P_MIDDLE_NAME", p == null ? null : p.middleName())
                .addValue("P_LAST_NAME", p == null ? null : p.lastName())
                .addValue("P_SEX", p == null ? null : p.sex())
                .addValue("P_DATE_OF_BIRTH", p == null ? null : sqlDate(p.dateOfBirth()))
                .addValue("P_PLACE_OF_BIRTH", p == null ? null : p.placeOfBirth())
                .addValue("P_BIRTH_COUNTRY", p == null ? null : p.birthCountry())
                .addValue("P_PASSPORT_NO", p == null ? null : p.passportNo())
                .addValue("P_PPT_ISS_DATE", p == null ? null : sqlDate(p.pptIssDate()))
                .addValue("P_PPT_EXP_DATE", p == null ? null : sqlDate(p.pptExpDate()))
                .addValue("P_NATIONAL_ID", p == null ? null : p.nationalId())
                .addValue("P_MARITAL_STATUS", p == null ? null : p.maritalStatus())
                .addValue("P_EMAIL", p == null ? null : p.email())
                .addValue("P_MOBILE_NUMBER", p == null ? null : p.mobileNumber())
                .addValue("P_MOB_ISD_NO", p == null ? null : p.mobIsdNo())

                // STTM_CUST_PROFESSIONAL
                .addValue("P_EMPLOYER", w == null ? null : w.employer())
                .addValue("P_EMPLOYMENT_STATUS", w == null ? null : w.employmentStatus())
                .addValue("P_EMPLOYMENT_TENURE", w == null ? null : w.employmentTenure())
                .addValue("P_DESIGNATION", w == null ? null : w.designation())
                .addValue("P_PREV_EMPLOYER", w == null ? null : w.prevEmployer())
                .addValue("P_PREV_DESIGNATION", w == null ? null : w.prevDesignation())
                .addValue("P_SALARY", w == null ? null : w.salary())
                .addValue("P_SALARY_FREQ", w == null ? null : w.salaryFreq())
                .addValue("P_CCY_PERS_INCEXP", w == null ? null : w.ccyPersIncexp())

                // STTM_CUST_CORPORATE
                .addValue("P_COMPANY_TYPE", co == null ? null : co.companyType())
                .addValue("P_BUSINESS_NATURE", co == null ? null : co.businessNature())
                .addValue("P_GROUP_NAME", co == null ? null : co.groupName())
                .addValue("P_EMPLOYEE_NUMBER", co == null ? null : co.employeeNumber())
                .addValue("P_ANNUAL_TURNOVER", co == null ? null : co.annualTurnover())
                .addValue("P_PARENT_CMPNY_COUNTRY", co == null ? null : co.parentCmpnyCountry())
                .addValue("P_OTHR_COMPANY_TYPE", co == null ? null : co.othrCompanyType())
                .addValue("P_INCORPORATION_NO", co == null ? null : co.incorporationNo())
                .addValue("P_INCORPORATION_DATE", co == null ? null : sqlDate(co.incorporationDate()))
                .addValue("P_INCORPORATION_COUNTRY", co == null ? null : co.incorporationCountry())
                .addValue("P_REGISTERED_ADDRESS1", co == null ? null : co.registeredAddress1())
                .addValue("P_REGISTERED_ADDRESS2", co == null ? null : co.registeredAddress2())
                .addValue("P_REGISTERED_ADDRESS3", co == null ? null : co.registeredAddress3())
                .addValue("P_REGISTERED_ADDRESS4", co == null ? null : co.registeredAddress4())
                .addValue("P_KYC_COMMENTS", co == null ? null : co.kycComments())
                .addValue("P_KYC_NXT_REVIEW_DATE", co == null ? null : sqlDate(co.kycNxtReviewDate()));

        // CREATE_CUSTOMER has no OUT parameters in the signature supplied.
        createCustomerProcedure.execute(params);
    }

    private static Date sqlDate(LocalDate value) {
        return value == null ? null : Date.valueOf(value);
    }
}
