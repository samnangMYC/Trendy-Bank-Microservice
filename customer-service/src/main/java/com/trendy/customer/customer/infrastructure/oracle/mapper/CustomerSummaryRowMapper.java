package com.trendy.customer.customer.infrastructure.oracle.mapper;

import com.trendy.customer.customer.application.dto.CorporateInformation;
import com.trendy.customer.customer.application.dto.CustomerSummary;
import com.trendy.customer.customer.application.dto.PersonalInformation;
import com.trendy.customer.customer.application.dto.ProfessionalInformation;
import org.springframework.jdbc.core.RowMapper;

import java.sql.ResultSet;
import java.sql.SQLException;

import static com.trendy.customer.customer.infrastructure.oracle.mapper.OracleColumns.date;
import static com.trendy.customer.customer.infrastructure.oracle.mapper.OracleColumns.integer;

/** Maps a row of VW_CUSTOMER_SEARCH. A detail group is null if the customer has no such record. */
public final class CustomerSummaryRowMapper implements RowMapper<CustomerSummary> {

    @Override
    public CustomerSummary mapRow(ResultSet rs, int rowNum) throws SQLException {
        return new CustomerSummary(
                rs.getString("CUSTOMER_NO"),
                rs.getString("CUSTOMER_TYPE"),
                rs.getString("CUSTOMER_CATEGORY"),
                rs.getString("CUSTOMER_NAME1"),
                rs.getString("SHORT_NAME"),
                rs.getString("LOCAL_BRANCH"),
                rs.getString("CUSTOMER_NAME2"),
                rs.getString("FULL_NAME"),
                rs.getString("SHORT_NAME2"),
                rs.getString("ADDRESS_LINE1"),
                rs.getString("ADDRESS_LINE2"),
                rs.getString("ADDRESS_LINE3"),
                rs.getString("ADDRESS_LINE4"),
                rs.getString("COUNTRY"),
                rs.getString("NATIONALITY"),
                rs.getString("LANGUAGE"),
                rs.getString("PINCODE"),
                rs.getString("ACCESS_GROUP"),
                rs.getString("CUST_CLASSIFICATION"),
                rs.getString("CUST_GROUP"),
                rs.getString("KYC_DETAILS"),
                rs.getString("KYC_REF_NO"),
                rs.getString("UNIQUE_ID_NAME"),
                rs.getString("UNIQUE_ID_VALUE"),
                personal(rs),
                professional(rs),
                corporate(rs)
        );
    }

    private static PersonalInformation personal(ResultSet rs) throws SQLException {
        if (rs.getString("P_CUSTOMER_NO") == null) return null;

        return new PersonalInformation(
                rs.getString("P_FIRST_NAME"),
                rs.getString("P_MIDDLE_NAME"),
                rs.getString("P_LAST_NAME"),
                rs.getString("P_SEX"),
                date(rs, "P_DATE_OF_BIRTH"),
                rs.getString("P_PLACE_OF_BIRTH"),
                rs.getString("P_BIRTH_COUNTRY"),
                rs.getString("P_PASSPORT_NO"),
                date(rs, "P_PPT_ISS_DATE"),
                date(rs, "P_PPT_EXP_DATE"),
                rs.getString("P_NATIONAL_ID"),
                rs.getString("P_MARITAL_STATUS"),
                rs.getString("P_E_MAIL"),
                rs.getString("P_MOBILE_NUMBER"),
                rs.getString("P_MOB_ISD_NO")
        );
    }

    private static ProfessionalInformation professional(ResultSet rs) throws SQLException {
        if (rs.getString("PR_CUSTOMER_NO") == null) return null;

        return new ProfessionalInformation(
                rs.getString("PR_EMPLOYER"),
                rs.getString("PR_EMPLOYMENT_STATUS"),
                integer(rs, "PR_EMPLOYMENT_TENURE"),
                rs.getString("PR_DESIGNATION"),
                rs.getString("PR_PREV_EMPLOYER"),
                rs.getString("PR_PREV_DESIGNATION"),
                rs.getBigDecimal("PR_SALARY"),
                rs.getString("PR_SALARY_FREQ"),
                rs.getString("PR_CCY_PERS_INCEXP")
        );
    }

    private static CorporateInformation corporate(ResultSet rs) throws SQLException {
        if (rs.getString("CO_CUSTOMER_NO") == null) return null;

        return new CorporateInformation(
                rs.getString("CO_COMPANY_TYPE"),
                rs.getString("CO_BUSINESS_NATURE"),
                rs.getString("CO_GROUP_NAME"),
                integer(rs, "CO_EMPLOYEE_NUMBER"),
                rs.getBigDecimal("CO_ANNUAL_TURNOVER"),
                rs.getString("CO_PARENT_CMPNY_COUNTRY"),
                rs.getString("CO_OTHR_COMPANY_TYPE"),
                rs.getString("CO_INCORPORATION_NO"),
                date(rs, "CO_INCORPORATION_DATE"),
                rs.getString("CO_INCORPORATION_COUNTRY"),
                rs.getString("CO_REGISTERED_ADDRESS1"),
                rs.getString("CO_REGISTERED_ADDRESS2"),
                rs.getString("CO_REGISTERED_ADDRESS3"),
                rs.getString("CO_REGISTERED_ADDRESS4"),
                rs.getString("CO_KYC_COMMENTS"),
                date(rs, "CO_KYC_NXT_REVIEW_DATE")
        );
    }
}
