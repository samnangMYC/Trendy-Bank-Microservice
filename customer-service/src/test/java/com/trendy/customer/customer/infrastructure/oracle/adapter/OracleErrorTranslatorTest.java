package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.customer.application.exception.CustomerServicingError;
import com.trendy.customer.customer.application.exception.CustomerServicingException;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.UncategorizedSQLException;

import java.sql.SQLException;

import static org.assertj.core.api.Assertions.assertThat;

class OracleErrorTranslatorTest {

    @ParameterizedTest
    @CsvSource({
            "20001, INVALID_REQUEST",
            "20010, INVALID_REQUEST",
            "20201, INVALID_REQUEST",
            "20202, CUSTOMER_NOT_FOUND",
            "20203, CUSTOMER_INACTIVE",
            "20204, CUSTOMER_NOT_AUTHORIZED",
            "20205, REQUEST_ALREADY_PENDING",
            "20206, CUSTOMER_CHANGED",
            "20207, NOTHING_TO_CHANGE",
            "20208, OPEN_ACCOUNTS_EXIST",
            "20209, CUSTOMER_ALREADY_ACTIVE",
            "20210, USER_NOT_ACTIVE",
            "20211, CUSTOMER_DECEASED"})
    void translatesBusinessErrors(int code, CustomerServicingError expected) {
        RuntimeException result = OracleErrorTranslator.translate(
                oracleError(code, "ORA-" + code + ": Refused.\nORA-06512: at line 1"));

        assertThat(result).isInstanceOf(CustomerServicingException.class).hasMessage("Refused.");
        assertThat(((CustomerServicingException) result).getError()).isEqualTo(expected);
    }

    @Test
    void keepsOtherErrors() {
        DataAccessException error = oracleError(942, "ORA-00942: table or view does not exist");

        assertThat(OracleErrorTranslator.translate(error)).isSameAs(error);
    }

    private static DataAccessException oracleError(int code, String message) {
        return new UncategorizedSQLException("call", null, new SQLException(message, "72000", code));
    }
}
