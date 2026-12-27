package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.customer.application.exception.CustomerServicingError;
import com.trendy.customer.customer.application.exception.CustomerServicingException;
import org.springframework.dao.DataAccessException;

import java.sql.SQLException;
import java.util.Map;

import static java.util.Map.entry;

/** Turns business errors raised by the Oracle packages into CustomerServicingException. */
final class OracleErrorTranslator {

    // Raised by PKG_CUSTOMER_SERVICING
    private static final Map<Integer, CustomerServicingError> SERVICING_ERRORS = Map.ofEntries(
            entry(20201, CustomerServicingError.INVALID_REQUEST),
            entry(20202, CustomerServicingError.CUSTOMER_NOT_FOUND),
            entry(20203, CustomerServicingError.CUSTOMER_INACTIVE),
            entry(20204, CustomerServicingError.CUSTOMER_NOT_AUTHORIZED),
            entry(20205, CustomerServicingError.REQUEST_ALREADY_PENDING),
            entry(20206, CustomerServicingError.CUSTOMER_CHANGED),
            entry(20207, CustomerServicingError.NOTHING_TO_CHANGE),
            entry(20208, CustomerServicingError.OPEN_ACCOUNTS_EXIST),
            entry(20209, CustomerServicingError.CUSTOMER_ALREADY_ACTIVE),
            entry(20210, CustomerServicingError.USER_NOT_ACTIVE),
            entry(20211, CustomerServicingError.CUSTOMER_DECEASED));

    private OracleErrorTranslator() {
    }

    /** Returns the given exception itself if it is not a business error. */
    static RuntimeException translate(DataAccessException ex) {
        if (ex.getCause() instanceof SQLException sql) {
            CustomerServicingError error = businessError(sql.getErrorCode());
            if (error != null) {
                return new CustomerServicingException(error, businessMessage(sql));
            }
        }
        return ex;
    }

    private static CustomerServicingError businessError(int code) {
        // PKG_CUSTOMER_MAINTENANCE.CREATE_CUSTOMER: missing or inconsistent values
        if (code >= 20001 && code <= 20010) {
            return CustomerServicingError.INVALID_REQUEST;
        }
        return SERVICING_ERRORS.get(code);
    }

    // The first line is the package's own text; the rest is the Oracle call stack.
    private static String businessMessage(SQLException sql) {
        return sql.getMessage().lines().findFirst().orElse("")
                .replaceFirst("^ORA-\\d{5}:\\s*", "");
    }
}
