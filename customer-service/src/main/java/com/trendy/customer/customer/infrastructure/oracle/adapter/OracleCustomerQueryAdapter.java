package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.customer.application.dto.*;
import com.trendy.customer.customer.application.port.out.CustomerQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.EmptyResultDataAccessException;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.util.Locale;
import java.util.Optional;

@Repository
@RequiredArgsConstructor
public class OracleCustomerQueryAdapter implements CustomerQueryPort {

    private final NamedParameterJdbcTemplate jdbcTemplate;

    @Override
    public CustomerSearchResult search(SearchCustomersQuery query) {
        var params = new MapSqlParameterSource();
        String where = buildWhere(query, params);

        Long count = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM VW_CUSTOMER_SEARCH" + where,
                params, Long.class
        );

        long total = count == null ? 0 : count;

        params.addValue("offset", (long) query.page() * query.size());
        params.addValue("size", query.size());

        var customers = jdbcTemplate.query("""
            SELECT *
            FROM VW_CUSTOMER_SEARCH
            """ + where + """
            ORDER BY CUSTOMER_NO
            OFFSET :offset ROWS FETCH NEXT :size ROWS ONLY
            """, params, this::mapCustomer);

        return new CustomerSearchResult(
                customers, query.page(), query.size(), total,
                (int) Math.ceil((double) total / query.size())
        );
    }

    @Override
    public Optional<CustomerSummary> findByCustomerNo(String customerNo) {
        var params = new MapSqlParameterSource("customerNo", customerNo);

        try {
            return Optional.ofNullable(jdbcTemplate.queryForObject("""
            SELECT *
            FROM VW_CUSTOMER_SEARCH
            WHERE CUSTOMER_NO = :customerNo
            """, params, this::mapCustomer));
        } catch (EmptyResultDataAccessException ex) {
            return Optional.empty();
        }
    }

    private CustomerSummary mapCustomer(ResultSet rs, int row) throws SQLException {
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

    private PersonalInformation personal(ResultSet rs) throws SQLException {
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

    private ProfessionalInformation professional(ResultSet rs) throws SQLException {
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

    private CorporateInformation corporate(ResultSet rs) throws SQLException {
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

    private LocalDate date(ResultSet rs, String column) throws SQLException {
        var value = rs.getDate(column);
        return value == null ? null : value.toLocalDate();
    }

    private Integer integer(ResultSet rs, String column) throws SQLException {
        Number value = (Number) rs.getObject(column);
        return value == null ? null : value.intValue();
    }

    private String buildWhere(SearchCustomersQuery q, MapSqlParameterSource p) {
        var sql = new StringBuilder(" WHERE 1 = 1 ");

        if (q.search() != null && !q.search().isBlank()) {
            sql.append("""
                AND (
                    UPPER(CUSTOMER_NO) LIKE :search
                    OR UPPER(CUSTOMER_NAME1) LIKE :search
                    OR UPPER(SHORT_NAME) LIKE :search
                )
                """);
            p.addValue("search", "%" + q.search().trim().toUpperCase(Locale.ROOT) + "%");
        }

        addFilter(sql, p, "CUSTOMER_TYPE", "customerType", q.customerType());
        addFilter(sql, p, "CUSTOMER_CATEGORY", "customerCategory", q.customerCategory());
        addFilter(sql, p, "LOCAL_BRANCH", "localBranch", q.localBranch());

        return sql.toString();
    }

    private void addFilter(
            StringBuilder sql,
            MapSqlParameterSource params,
            String column,
            String name,
            String value
    ) {
        if (value != null && !value.isBlank()) {
            sql.append(" AND UPPER(").append(column).append(") = :").append(name);
            params.addValue(name, value.trim().toUpperCase(Locale.ROOT));
        }
    }
}
