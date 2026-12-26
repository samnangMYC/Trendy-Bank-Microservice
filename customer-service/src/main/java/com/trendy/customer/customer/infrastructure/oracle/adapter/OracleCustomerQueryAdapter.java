package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerSummary;
import com.trendy.customer.customer.application.dto.SearchCustomersQuery;
import com.trendy.customer.customer.application.port.out.CustomerQueryPort;
import com.trendy.customer.customer.infrastructure.oracle.mapper.CustomerSummaryRowMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.support.DataAccessUtils;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;

@Repository
@RequiredArgsConstructor
public class OracleCustomerQueryAdapter implements CustomerQueryPort {

    private static final RowMapper<CustomerSummary> CUSTOMER_MAPPER = new CustomerSummaryRowMapper();

    private final NamedParameterJdbcTemplate jdbcTemplate;
    private final OraclePageReader pageReader;

    @Override
    public PageResult<CustomerSummary> search(SearchCustomersQuery query) {
        var params = new MapSqlParameterSource();
        String source = "FROM VW_CUSTOMER_SEARCH" + where(query, params);

        return pageReader.read("*", source, "CUSTOMER_NO", params, query.page(), query.size(), CUSTOMER_MAPPER);
    }

    @Override
    public Optional<CustomerSummary> findByCustomerNo(String customerNo) {
        return DataAccessUtils.optionalResult(jdbcTemplate.query(
                "SELECT * FROM VW_CUSTOMER_SEARCH WHERE CUSTOMER_NO = :customerNo",
                Map.of("customerNo", customerNo), CUSTOMER_MAPPER));
    }

    @Override
    public boolean existsByCustomerNo(String customerNo) {
        Integer count = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM VW_CUSTOMER_SEARCH WHERE CUSTOMER_NO = :customerNo",
                Map.of("customerNo", customerNo), Integer.class);
        return count != null && count > 0;
    }

    private static String where(SearchCustomersQuery query, MapSqlParameterSource params) {
        List<String> conditions = new ArrayList<>();

        if (query.search() != null) {
            conditions.add("(UPPER(CUSTOMER_NO) LIKE :search"
                    + " OR UPPER(CUSTOMER_NAME1) LIKE :search"
                    + " OR UPPER(SHORT_NAME) LIKE :search)");
            params.addValue("search", "%" + query.search().toUpperCase(Locale.ROOT) + "%");
        }
        addFilter(conditions, params, "CUSTOMER_TYPE", "customerType", query.customerType());
        addFilter(conditions, params, "CUSTOMER_CATEGORY", "customerCategory", query.customerCategory());
        addFilter(conditions, params, "LOCAL_BRANCH", "localBranch", query.localBranch());

        return conditions.isEmpty() ? "" : " WHERE " + String.join(" AND ", conditions);
    }

    private static void addFilter(List<String> conditions, MapSqlParameterSource params,
                                  String column, String name, String value) {
        if (value != null) {
            conditions.add("UPPER(" + column + ") = :" + name);
            params.addValue(name, value);
        }
    }
}
