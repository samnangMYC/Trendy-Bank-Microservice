package com.trendy.customer.customer.infrastructure.oracle.mapper;

import com.trendy.customer.customer.application.dto.CustomerStatus;

import java.sql.Date;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;

/** Reads the column conventions shared by the customer views. */
public final class OracleColumns {

    private OracleColumns() {
    }

    /** A Y/N column. */
    public static boolean flag(ResultSet rs, String column) throws SQLException {
        return "Y".equals(rs.getString(column));
    }

    public static LocalDate date(ResultSet rs, String column) throws SQLException {
        Date value = rs.getDate(column);
        return value == null ? null : value.toLocalDate();
    }

    public static Integer integer(ResultSet rs, String column) throws SQLException {
        Number value = (Number) rs.getObject(column);
        return value == null ? null : value.intValue();
    }

    /** Needs RECORD_STAT, AUTH_STAT, FROZEN and DECEASED in the result. */
    public static CustomerStatus status(ResultSet rs) throws SQLException {
        return CustomerStatus.of(rs.getString("RECORD_STAT"), rs.getString("AUTH_STAT"),
                flag(rs, "FROZEN"), flag(rs, "DECEASED"));
    }
}
