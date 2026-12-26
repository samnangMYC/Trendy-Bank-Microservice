package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.customer.application.dto.CustomerUpdateResult;
import com.trendy.customer.customer.application.dto.CustomerUpdateResult.UpdateStatus;
import com.trendy.customer.customer.application.dto.SubmitStatusRequestCommand;
import com.trendy.customer.customer.application.dto.UpdateCustomerCommand;
import com.trendy.customer.customer.application.port.out.CustomerServicingPort;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.CallableStatementCallback;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.json.JsonMapper;

import java.sql.Types;

/** Changes customers through PKG_CUSTOMER_SERVICING, which owns the business rules. */
@Repository
@RequiredArgsConstructor
public class OracleCustomerServicingAdapter implements CustomerServicingPort {

    // In: customer, version, changes as JSON, maker. Out: status, request reference, version.
    private static final String UPDATE_CUSTOMER =
            "{call PKG_CUSTOMER_SERVICING.UPDATE_CUSTOMER(?, ?, ?, ?, ?, ?, ?)}";

    // In: customer, action, reason, maker. Out: request reference.
    private static final String SUBMIT_STATUS_REQUEST =
            "{call PKG_CUSTOMER_SERVICING.SUBMIT_STATUS_REQUEST(?, ?, ?, ?, ?)}";

    private final JdbcTemplate jdbcTemplate;
    private final JsonMapper jsonMapper;

    @Override
    public CustomerUpdateResult updateCustomer(UpdateCustomerCommand command) {
        String changes = jsonMapper.writeValueAsString(command.changes());

        return call(UPDATE_CUSTOMER, statement -> {
            statement.setString(1, command.customerNo());
            statement.setInt(2, command.modNo());
            statement.setString(3, changes);
            statement.setString(4, command.makerId());
            statement.registerOutParameter(5, Types.VARCHAR);
            statement.registerOutParameter(6, Types.VARCHAR);
            statement.registerOutParameter(7, Types.INTEGER);
            statement.execute();
            return new CustomerUpdateResult(
                    command.customerNo(),
                    UpdateStatus.valueOf(statement.getString(5)),
                    statement.getString(6),
                    statement.getInt(7));
        });
    }

    @Override
    public String submitStatusRequest(SubmitStatusRequestCommand command) {
        return call(SUBMIT_STATUS_REQUEST, statement -> {
            statement.setString(1, command.customerNo());
            statement.setString(2, command.action().name());
            statement.setString(3, command.reason());
            statement.setString(4, command.makerId());
            statement.registerOutParameter(5, Types.VARCHAR);
            statement.execute();
            return statement.getString(5);
        });
    }

    private <T> T call(String sql, CallableStatementCallback<T> action) {
        try {
            return jdbcTemplate.execute(sql, action);
        } catch (DataAccessException ex) {
            throw OracleErrorTranslator.translate(ex);
        }
    }
}
