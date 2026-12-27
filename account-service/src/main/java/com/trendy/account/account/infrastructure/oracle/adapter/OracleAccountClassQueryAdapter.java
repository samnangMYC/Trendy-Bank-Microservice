package com.trendy.account.account.infrastructure.oracle.adapter;

import com.trendy.account.account.application.dto.AccountClass;
import com.trendy.account.account.application.dto.AccountClassCurrency;
import com.trendy.account.account.exception.CoreBankingIntegrationException;
import com.trendy.account.account.port.out.AccountClassQueryPort;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Optional;

/**
 * Reads account classes through VW_ACCOUNT_CLASS and VW_ACCOUNT_CLASS_CURRENCY.
 */
@Repository
@RequiredArgsConstructor
public class OracleAccountClassQueryAdapter implements AccountClassQueryPort {

    private static final String SELECT_CLASSES = """
            SELECT CLASS_CODE, DESCRIPTION, CLASS_TYPE, DORMANCY_DAYS, STATEMENT_TYPE,
                   STATEMENT_CYCLE, STATEMENT_DAY, LIMIT_CHECK_REQUIRED, OVERDRAFT_FACILITY,
                   INTEREST_INCLUDED, PASSBOOK_FACILITY, CHEQUE_BOOK_FACILITY, ATM_FACILITY,
                   CLASS_STATUS
            FROM VW_ACCOUNT_CLASS
            """;

    private static final String SELECT_CURRENCIES = """
            SELECT CURRENCY, MIN_BALANCE, MIN_OPENING_BALANCE, OPENING_CHARGES,
                   ATM_CASH_LIMIT, ATM_TRANSACTION_LIMIT
            FROM VW_ACCOUNT_CLASS_CURRENCY
            WHERE CLASS_CODE = ?
            ORDER BY CURRENCY
            """;

    private final JdbcTemplate jdbcTemplate;

    @Override
    public List<AccountClass> findAll() {
        return query(SELECT_CLASSES + " ORDER BY CLASS_CODE",
                OracleAccountClassQueryAdapter::mapClass);
    }

    @Override
    public Optional<AccountClass> findByCode(String classCode) {
        return query(SELECT_CLASSES + " WHERE CLASS_CODE = ?",
                OracleAccountClassQueryAdapter::mapClass, classCode).stream().findFirst();
    }

    @Override
    public List<AccountClassCurrency> findCurrencies(String classCode) {
        return query(SELECT_CURRENCIES, OracleAccountClassQueryAdapter::mapCurrency, classCode);
    }

    private <T> List<T> query(String sql, RowMapper<T> mapper, Object... args) {
        try {
            return jdbcTemplate.query(sql, mapper, args);
        } catch (DataAccessException ex) {
            throw new CoreBankingIntegrationException("Failed to read FLEXCUBE account classes", ex);
        }
    }

    private static AccountClass mapClass(ResultSet rs, int rowNum) throws SQLException {
        return new AccountClass(
                rs.getString("CLASS_CODE"),
                rs.getString("DESCRIPTION"),
                rs.getString("CLASS_TYPE"),
                rs.getObject("DORMANCY_DAYS", Integer.class),
                rs.getString("STATEMENT_TYPE"),
                rs.getString("STATEMENT_CYCLE"),
                rs.getObject("STATEMENT_DAY", Integer.class),
                rs.getString("LIMIT_CHECK_REQUIRED"),
                rs.getString("OVERDRAFT_FACILITY"),
                rs.getString("INTEREST_INCLUDED"),
                rs.getString("PASSBOOK_FACILITY"),
                rs.getString("CHEQUE_BOOK_FACILITY"),
                rs.getString("ATM_FACILITY"),
                rs.getString("CLASS_STATUS")
        );
    }

    private static AccountClassCurrency mapCurrency(ResultSet rs, int rowNum) throws SQLException {
        return new AccountClassCurrency(
                rs.getString("CURRENCY"),
                rs.getBigDecimal("MIN_BALANCE"),
                rs.getBigDecimal("MIN_OPENING_BALANCE"),
                rs.getBigDecimal("OPENING_CHARGES"),
                rs.getBigDecimal("ATM_CASH_LIMIT"),
                rs.getBigDecimal("ATM_TRANSACTION_LIMIT")
        );
    }
}
