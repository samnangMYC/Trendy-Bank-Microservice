package com.trendy.account.account.infrastructure.oracle.adapter;

import com.trendy.account.account.application.dto.SubmitClosureCommand;
import com.trendy.account.account.application.dto.SubmitStatusActionCommand;
import com.trendy.account.account.exception.AccountServicingError;
import com.trendy.account.account.exception.AccountServicingException;
import com.trendy.account.account.exception.CoreBankingIntegrationException;
import com.trendy.account.account.port.out.AccountServicingPort;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.CallableStatementCallback;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.SQLException;
import java.sql.Types;
import java.util.Optional;

/**
 * Submits maker-checker requests through PKG_ACCOUNT_SERVICING.
 * The package is maintained in the Oracle schema.
 */
@Repository
@RequiredArgsConstructor
public class OracleAccountServicingAdapter implements AccountServicingPort {

    // In: branch, account, action, reason, maker. Out: request reference.
    private static final String SUBMIT_STATUS_CHANGE =
            "{call PKG_ACCOUNT_SERVICING.SUBMIT_STATUS_CHANGE(?, ?, ?, ?, ?, ?)}";

    // In: branch, account, reason, maker, offset branch, offset account. Out: request reference.
    private static final String SUBMIT_CLOSURE =
            "{call PKG_ACCOUNT_SERVICING.SUBMIT_CLOSURE(?, ?, ?, ?, ?, ?, ?)}";

    private final JdbcTemplate jdbcTemplate;

    @Override
    public String submitStatusAction(SubmitStatusActionCommand command) {
        return submit(SUBMIT_STATUS_CHANGE,
                command.branchCode(), command.accountNo(), command.action().name(),
                command.reason(), command.makerId());
    }

    @Override
    public String submitClosure(SubmitClosureCommand command) {
        return submit(SUBMIT_CLOSURE,
                command.branchCode(), command.accountNo(), command.reason(), command.makerId(),
                command.offsetBranchCode(), command.offsetAccountNo());
    }

    // Binds the inputs in order; the last parameter is the returned reference.
    private String submit(String call, String... inputs) {
        try {
            return jdbcTemplate.execute(call, (CallableStatementCallback<String>) statement -> {
                for (int i = 0; i < inputs.length; i++) {
                    statement.setString(i + 1, inputs[i]);
                }
                int output = inputs.length + 1;
                statement.registerOutParameter(output, Types.VARCHAR);
                statement.execute();
                return statement.getString(output);
            });
        } catch (DataAccessException ex) {
            throw translate(ex);
        }
    }

    private static RuntimeException translate(DataAccessException ex) {

        // Not the root cause: the driver nests its own non-SQL exception below this one.
        if (ex.getCause() instanceof SQLException sql) {
            Optional<AccountServicingError> error =
                    AccountServicingError.fromOracleCode(sql.getErrorCode());

            if (error.isPresent()) {
                return new AccountServicingException(error.get(), businessMessage(sql));
            }
        }

        return new CoreBankingIntegrationException(
                "Failed to submit FLEXCUBE account request", ex);
    }

    // The first line is the package's own text; the rest is the Oracle call stack.
    private static String businessMessage(SQLException sql) {
        return sql.getMessage().lines().findFirst().orElse("")
                .replaceFirst("^ORA-\\d{5}:\\s*", "");
    }
}
