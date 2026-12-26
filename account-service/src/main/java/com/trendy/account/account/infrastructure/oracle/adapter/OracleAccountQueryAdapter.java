package com.trendy.account.account.infrastructure.oracle.adapter;

import com.trendy.account.account.application.dto.AccountBalance;
import com.trendy.account.account.application.dto.AccountDetails;
import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.AccountStatus;
import com.trendy.account.account.application.dto.AccountSummary;
import com.trendy.account.account.application.dto.SearchAccountsQuery;
import com.trendy.account.account.exception.CoreBankingIntegrationException;
import com.trendy.account.account.port.out.AccountQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Date;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.util.List;

/**
 * Reads accounts through Oracle views, which own the joins and status rules.
 * The views are maintained in the Oracle schema.
 */
@Repository
@RequiredArgsConstructor
public class OracleAccountQueryAdapter implements AccountQueryPort {

    private static final String COUNT = "SELECT COUNT(*) FROM VW_ACCOUNT_SEARCH";

    private static final String SELECT = """
            SELECT ACCOUNT_NO, CUSTOMER_NO, CUSTOMER_NAME, BRANCH_CODE, BRANCH_NAME,
                   ACCOUNT_CLASS, ACCOUNT_CLASS_DESC, CURRENCY, ACCOUNT_DESC,
                   ACCOUNT_TYPE, JOINT_AC_INDICATOR, AC_OPEN_DATE, ACCOUNT_STATUS
            FROM VW_ACCOUNT_SEARCH
            """;

    // Branch and account number form the unique key, so pages are stable.
    private static final String PAGE = """
             ORDER BY BRANCH_CODE, ACCOUNT_NO
             OFFSET :offset ROWS FETCH NEXT :size ROWS ONLY
            """;

    private static final String SEARCH_CONDITION = """
             AND (UPPER(ACCOUNT_NO) LIKE :search ESCAPE '!'
                  OR UPPER(ACCOUNT_DESC) LIKE :search ESCAPE '!'
                  OR CUSTOMER_NO LIKE :search ESCAPE '!'
                  OR UPPER(CUSTOMER_NAME) LIKE :search ESCAPE '!')
            """;

    private static final String SELECT_DETAILS = """
            SELECT ACCOUNT_NO, CUSTOMER_NO, CUSTOMER_NAME, BRANCH_CODE,
                   BRANCH_NAME, ACCOUNT_CLASS, ACCOUNT_CLASS_DESC, CURRENCY,
                   ACCOUNT_DESC, ACCOUNT_TYPE, ALT_ACCOUNT_NO, IBAN,
                   JOINT_AC_INDICATOR, AC_OPEN_DATE, AC_STMT_DAY, AC_STMT_CYCLE,
                   AC_STMT_TYPE, MEDIA, CHEQUE_BOOK_FACILITY, ATM_FACILITY,
                   PASSBOOK_FACILITY, OFFLINE_LIMIT, MIN_REQD_BAL, NO_DEBIT,
                   NO_CREDIT, STOP_PAYMENT, BLOCKED, FROZEN, DORMANT,
                   DORMANCY_DATE, MAKER_ID, CHECKER_ID, ACCOUNT_STATUS
            FROM VW_ACCOUNT_DETAIL
            """;

    private static final String SELECT_BALANCES = """
            SELECT ACCOUNT_NO, BRANCH_CODE, CUSTOMER_NO, CURRENCY,
                   OPENING_BALANCE, CURRENT_BALANCE, AVAILABLE_BALANCE,
                   BLOCKED_AMOUNT, UNCOLLECTED_AMOUNT, UNAUTHORIZED_DEBIT,
                   UNAUTHORIZED_CREDIT, TODAY_DEBIT_TURNOVER,
                   TODAY_CREDIT_TURNOVER, MIN_REQUIRED_BALANCE, ACCOUNT_STATUS
            FROM VW_ACCOUNT_BALANCE
            """;

    private static final String COUNT_CUSTOMER =
            "SELECT COUNT(*) FROM VW_CUSTOMER_SEARCH WHERE CUSTOMER_NO = :customerNo";

    private final NamedParameterJdbcTemplate jdbcTemplate;

    @Override
    public AccountSearchResult search(SearchAccountsQuery query) {

        MapSqlParameterSource params = new MapSqlParameterSource();
        String where = buildWhere(query, params);

        try {
            Long count = jdbcTemplate.queryForObject(COUNT + where, params, Long.class);
            long total = count == null ? 0 : count;

            if (query.offset() >= total) {
                return AccountSearchResult.of(List.of(), query, total);
            }

            params.addValue("offset", query.offset());
            params.addValue("size", query.size());

            List<AccountSummary> accounts = jdbcTemplate.query(
                    SELECT + where + PAGE, params, OracleAccountQueryAdapter::mapAccount);

            return AccountSearchResult.of(accounts, query, total);

        } catch (DataAccessException ex) {
            throw new CoreBankingIntegrationException(
                    "Failed to search FLEXCUBE accounts", ex);
        }
    }

    @Override
    public List<AccountDetails> findDetails(String accountNo, String branchCode) {
        return findByAccountNo(SELECT_DETAILS, accountNo, branchCode,
                OracleAccountQueryAdapter::mapDetails, "Failed to read FLEXCUBE account details");
    }

    @Override
    public List<AccountBalance> findBalances(String accountNo, String branchCode) {
        return findByAccountNo(SELECT_BALANCES, accountNo, branchCode,
                OracleAccountQueryAdapter::mapBalance, "Failed to read FLEXCUBE account balance");
    }

    @Override
    public boolean customerExists(String customerNo) {
        try {
            Long count = jdbcTemplate.queryForObject(COUNT_CUSTOMER,
                    new MapSqlParameterSource("customerNo", customerNo), Long.class);
            return count != null && count > 0;

        } catch (DataAccessException ex) {
            throw new CoreBankingIntegrationException("Failed to read FLEXCUBE customer", ex);
        }
    }

    private <T> List<T> findByAccountNo(
            String select,
            String accountNo,
            String branchCode,
            RowMapper<T> mapper,
            String failureMessage) {

        MapSqlParameterSource params = new MapSqlParameterSource();
        StringBuilder where = new StringBuilder(" WHERE 1 = 1");
        addFilter(where, params, "ACCOUNT_NO", "accountNo", accountNo);
        addFilter(where, params, "BRANCH_CODE", "branchCode", branchCode);

        try {
            return jdbcTemplate.query(select + where, params, mapper);
        } catch (DataAccessException ex) {
            throw new CoreBankingIntegrationException(failureMessage, ex);
        }
    }

    // Only constant SQL is concatenated; every user value is a bind parameter.
    private static String buildWhere(SearchAccountsQuery query, MapSqlParameterSource params) {

        StringBuilder where = new StringBuilder(" WHERE 1 = 1");

        if (query.search() != null) {
            where.append(SEARCH_CONDITION);
            params.addValue("search", "%" + escapeLike(query.search()) + "%");
        }

        addFilter(where, params, "CUSTOMER_NO", "customerNo", query.customerNo());
        addFilter(where, params, "BRANCH_CODE", "branchCode", query.branchCode());
        addFilter(where, params, "ACCOUNT_CLASS", "accountClass", query.accountClass());
        addFilter(where, params, "CURRENCY", "currency", query.currency());
        addFilter(where, params, "ACCOUNT_STATUS", "status",
                query.status() == null ? null : query.status().name());

        return where.toString();
    }

    private static void addFilter(
            StringBuilder where,
            MapSqlParameterSource params,
            String column,
            String name,
            String value) {

        if (value != null) {
            where.append(" AND ").append(column).append(" = :").append(name);
            params.addValue(name, value);
        }
    }

    // Treat LIKE wildcards typed by the user as literal characters.
    private static String escapeLike(String value) {
        return value.replace("!", "!!").replace("%", "!%").replace("_", "!_");
    }

    private static AccountSummary mapAccount(ResultSet rs, int rowNum) throws SQLException {

        return new AccountSummary(
                rs.getString("ACCOUNT_NO"),
                rs.getString("CUSTOMER_NO"),
                rs.getString("CUSTOMER_NAME"),
                rs.getString("BRANCH_CODE"),
                rs.getString("BRANCH_NAME"),
                rs.getString("ACCOUNT_CLASS"),
                rs.getString("ACCOUNT_CLASS_DESC"),
                rs.getString("CURRENCY"),
                rs.getString("ACCOUNT_DESC"),
                rs.getString("ACCOUNT_TYPE"),
                rs.getString("JOINT_AC_INDICATOR"),
                toLocalDate(rs.getDate("AC_OPEN_DATE")),
                AccountStatus.valueOf(rs.getString("ACCOUNT_STATUS"))
        );
    }

    private static AccountDetails mapDetails(ResultSet rs, int rowNum) throws SQLException {

        return new AccountDetails(
                rs.getString("ACCOUNT_NO"),
                rs.getString("CUSTOMER_NO"),
                rs.getString("CUSTOMER_NAME"),
                rs.getString("BRANCH_CODE"),
                rs.getString("BRANCH_NAME"),
                rs.getString("ACCOUNT_CLASS"),
                rs.getString("ACCOUNT_CLASS_DESC"),
                rs.getString("CURRENCY"),
                rs.getString("ACCOUNT_DESC"),
                rs.getString("ACCOUNT_TYPE"),
                rs.getString("ALT_ACCOUNT_NO"),
                rs.getString("IBAN"),
                rs.getString("JOINT_AC_INDICATOR"),
                toLocalDate(rs.getDate("AC_OPEN_DATE")),
                rs.getObject("AC_STMT_DAY", Integer.class),
                rs.getString("AC_STMT_CYCLE"),
                rs.getString("AC_STMT_TYPE"),
                rs.getString("MEDIA"),
                rs.getString("CHEQUE_BOOK_FACILITY"),
                rs.getString("ATM_FACILITY"),
                rs.getString("PASSBOOK_FACILITY"),
                rs.getBigDecimal("OFFLINE_LIMIT"),
                rs.getBigDecimal("MIN_REQD_BAL"),
                rs.getString("NO_DEBIT"),
                rs.getString("NO_CREDIT"),
                rs.getString("STOP_PAYMENT"),
                rs.getString("BLOCKED"),
                rs.getString("FROZEN"),
                rs.getString("DORMANT"),
                toLocalDate(rs.getDate("DORMANCY_DATE")),
                rs.getString("MAKER_ID"),
                rs.getString("CHECKER_ID"),
                AccountStatus.valueOf(rs.getString("ACCOUNT_STATUS"))
        );
    }

    private static AccountBalance mapBalance(ResultSet rs, int rowNum) throws SQLException {

        return new AccountBalance(
                rs.getString("ACCOUNT_NO"),
                rs.getString("BRANCH_CODE"),
                rs.getString("CUSTOMER_NO"),
                rs.getString("CURRENCY"),
                rs.getBigDecimal("OPENING_BALANCE"),
                rs.getBigDecimal("CURRENT_BALANCE"),
                rs.getBigDecimal("AVAILABLE_BALANCE"),
                rs.getBigDecimal("BLOCKED_AMOUNT"),
                rs.getBigDecimal("UNCOLLECTED_AMOUNT"),
                rs.getBigDecimal("UNAUTHORIZED_DEBIT"),
                rs.getBigDecimal("UNAUTHORIZED_CREDIT"),
                rs.getBigDecimal("TODAY_DEBIT_TURNOVER"),
                rs.getBigDecimal("TODAY_CREDIT_TURNOVER"),
                rs.getBigDecimal("MIN_REQUIRED_BALANCE"),
                AccountStatus.valueOf(rs.getString("ACCOUNT_STATUS"))
        );
    }

    private static LocalDate toLocalDate(Date date) {
        return date == null ? null : date.toLocalDate();
    }
}
