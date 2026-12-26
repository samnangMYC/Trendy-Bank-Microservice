package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerChange;
import com.trendy.customer.customer.application.dto.CustomerField;
import com.trendy.customer.customer.application.dto.CustomerStatus;
import com.trendy.customer.customer.application.port.out.CustomerHistoryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.stereotype.Repository;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.util.Arrays;
import java.util.Map;
import java.util.stream.Collectors;

@Repository
@RequiredArgsConstructor
public class OracleCustomerHistoryAdapter implements CustomerHistoryPort {

    private static final Map<String, String> FIELD_PATHS = Arrays.stream(CustomerField.values())
            .collect(Collectors.toMap(CustomerField::name, CustomerField::path));

    private final OraclePageReader pageReader;

    @Override
    public PageResult<CustomerChange> findHistory(String customerNo, int page, int size) {
        return pageReader.read(
                "MOD_NO, ACTION_CODE, FIELD_NAME, OLD_VALUE, NEW_VALUE,"
                        + " REQUEST_REF_NO, MAKER_ID, CHECKER_ID, CHANGED_AT",
                "FROM VW_CUSTOMER_HISTORY WHERE CUSTOMER_NO = :customerNo",
                "LOG_ID DESC",
                new MapSqlParameterSource("customerNo", customerNo),
                page, size, OracleCustomerHistoryAdapter::mapChange);
    }

    private static CustomerChange mapChange(ResultSet rs, int row) throws SQLException {
        String column = rs.getString("FIELD_NAME");
        boolean statusChange = "RECORD_STAT".equals(column);

        return new CustomerChange(
                rs.getInt("MOD_NO"),
                rs.getString("ACTION_CODE"),
                statusChange ? "status" : FIELD_PATHS.getOrDefault(column, column),
                statusChange ? recordStatus(rs.getString("OLD_VALUE")) : rs.getString("OLD_VALUE"),
                statusChange ? recordStatus(rs.getString("NEW_VALUE")) : rs.getString("NEW_VALUE"),
                rs.getString("REQUEST_REF_NO"),
                rs.getString("MAKER_ID"),
                rs.getString("CHECKER_ID"),
                rs.getObject("CHANGED_AT", LocalDateTime.class));
    }

    private static String recordStatus(String recordStat) {
        return ("C".equals(recordStat) ? CustomerStatus.INACTIVE : CustomerStatus.ACTIVE).name();
    }
}
