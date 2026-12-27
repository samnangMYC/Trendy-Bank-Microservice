package com.trendy.account.account.infrastructure.oracle.adapter;

import com.trendy.account.account.application.dto.AccountCreationResult;
import com.trendy.account.account.application.dto.CreateAccountCommand;
import com.trendy.account.account.exception.CoreBankingBusinessException;
import com.trendy.account.account.exception.CoreBankingIntegrationException;
import com.trendy.account.account.port.out.AccountMaintenancePort;

import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.ConnectionCallback;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.CallableStatement;
import java.sql.Date;
import java.sql.SQLException;
import java.sql.Types;

import java.util.Set;

@Repository
public class OracleAccountMaintenanceAdapter implements AccountMaintenancePort {

    private static final String CREATE_ACCOUNT = """
            BEGIN
                PKG_ACCOUNT_MAINTENANCE.CREATE_ACCOUNT(
                    P_BRANCH_CODE          => ?,
                    P_CUST_AC_NO           => ?,
                    P_CUST_NO              => ?,
                    P_CCY                  => ?,
                    P_ACCOUNT_CLASS        => ?,
                    P_AC_DESC              => ?,
                    P_JOINT_AC_INDICATOR   => ?,
                    P_AC_OPEN_DATE         => ?,
                    P_AC_STMT_DAY          => ?,
                    P_AC_STMT_CYCLE        => ?,
                    P_AC_STMT_TYPE         => ?,
                    P_CHEQUE_BOOK_FACILITY => ?,
                    P_ATM_FACILITY         => ?,
                    P_PASSBOOK_FACILITY    => ?,
                    P_OFFLINE_LIMIT        => ?,
                    P_MIN_REQD_BAL         => ?,
                    P_ACCOUNT_TYPE         => ?,
                    P_MEDIA                => ?,
                    P_MAKER_ID             => ?
                );
            END;
            """;

    private static final Set<Integer> BUSINESS_ERROR_CODES = Set.of(
            20002, // Required account information missing
            20003, // Invalid offline limit
            20004, // Customer CIF not found or unauthorized
            20005, // Account class not found or unauthorized
            20006, // Account already exists
            20007, // Branch does not exist
            20009, // Invalid minimum required balance
            20011, // Invalid statement day
            20012  // Invalid facility configuration
    );

    private static final String DEFAULT_ERROR_MESSAGE =
            "Account opening rejected by core banking validation.";

    private final JdbcTemplate jdbcTemplate;

    public OracleAccountMaintenanceAdapter(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @Override
    public AccountCreationResult openAccount(CreateAccountCommand command) {

        try {

            return jdbcTemplate.execute(
                    (ConnectionCallback<AccountCreationResult>) connection -> {

                        try (CallableStatement statement =
                                     connection.prepareCall(CREATE_ACCOUNT)) {

                            // -----------------------------------------
                            // 1. Account Identification
                            // -----------------------------------------

                            statement.setString(1, command.branchCode());
                            statement.setString(2, command.acGlNo());
                            statement.setString(3, command.customerNo());
                            statement.setString(4, command.currency());
                            statement.setString(5, command.accountClass());
                            statement.setString(6, command.accountDesc());

                            // -----------------------------------------
                            // 2. Account Configuration
                            // -----------------------------------------

                            statement.setString(7, command.jointAcIndicator());

                            if (command.acOpenDate() == null) {
                                statement.setNull(8, Types.DATE);
                            } else {
                                statement.setDate(
                                        8,
                                        Date.valueOf(command.acOpenDate())
                                );
                            }

                            if (command.acStmtDay() == null) {
                                statement.setNull(9, Types.INTEGER);
                            } else {
                                statement.setInt(9, command.acStmtDay());
                            }

                            statement.setString(10, command.acStmtCycle());
                            statement.setString(11, command.acStmtType());

                            // -----------------------------------------
                            // 3. Account Facilities
                            // -----------------------------------------

                            statement.setString(12, command.chequeBookFacility());
                            statement.setString(13, command.atmFacility());
                            statement.setString(14, command.passbookFacility());

                            // -----------------------------------------
                            // 4. Account Limits
                            // -----------------------------------------

                            if (command.offlineLimit() == null) {
                                statement.setNull(15, Types.NUMERIC);
                            } else {
                                statement.setBigDecimal(
                                        15,
                                        command.offlineLimit()
                                );
                            }

                            if (command.minReqdBal() == null) {
                                statement.setNull(16, Types.NUMERIC);
                            } else {
                                statement.setBigDecimal(
                                        16,
                                        command.minReqdBal()
                                );
                            }

                            // -----------------------------------------
                            // 5. Additional Configuration
                            // -----------------------------------------

                            statement.setString(17, command.accountType());
                            statement.setString(18, command.media());
                            statement.setString(19, command.makerId());

                            // -----------------------------------------
                            // 6. Execute FLEXCUBE Account Maintenance
                            // -----------------------------------------

                            statement.execute();

                            // -----------------------------------------
                            // 7. Return Result
                            // -----------------------------------------

                            return new AccountCreationResult(
                                    // Account identification
                                    command.acGlNo(),
                                    command.customerNo(),
                                    command.branchCode(),
                                    command.accountClass(),
                                    command.currency(),
                                    command.accountDesc(),
                                    command.customerName(),

                                    // Account configuration
                                    command.jointAcIndicator(),
                                    command.acOpenDate(),
                                    command.acStmtDay(),
                                    command.acStmtCycle(),
                                    command.acStmtType(),

                                    // Account facilities
                                    command.chequeBookFacility(),
                                    command.atmFacility(),
                                    command.passbookFacility(),

                                    // Account limits
                                    command.offlineLimit(),
                                    command.minReqdBal(),

                                    // Additional configuration
                                    command.accountType(),
                                    command.media(),
                                    command.makerId(),

                                    // Account status
                                    "PENDING_AUTHORIZATION"
                            );
                        }
                    });

        } catch (DataAccessException ex) {

            SQLException sqlException = findBusinessSQLException(ex);

            if (sqlException != null) {

                int code = sqlException.getErrorCode();

                throw new CoreBankingBusinessException(
                        "-" + code,
                        extractOracleMessage(sqlException.getMessage())
                );
            }

            throw new CoreBankingIntegrationException(
                    "Failed to execute FLEXCUBE account-opening operation",
                    ex
            );
        }
    }

    // -----------------------------------------
    // Find Oracle Business Exception
    // -----------------------------------------

    private SQLException findBusinessSQLException(Throwable exception) {

        for (Throwable cause = exception;
             cause != null;
             cause = cause.getCause()) {

            if (cause instanceof SQLException sqlException) {

                for (SQLException sql = sqlException;
                     sql != null;
                     sql = sql.getNextException()) {

                    if (BUSINESS_ERROR_CODES.contains(sql.getErrorCode())) {
                        return sql;
                    }
                }
            }
        }

        return null;
    }

    // -----------------------------------------
    // Extract Oracle Error Message
    // -----------------------------------------

    private String extractOracleMessage(String message) {

        if (message == null || message.isBlank()) {
            return DEFAULT_ERROR_MESSAGE;
        }

        return message.lines()
                .map(String::trim)
                .filter(line -> !line.isBlank())
                .map(line -> line.replaceFirst(
                        "^ORA-\\d{5}:\\s*", ""
                ))
                .findFirst()
                .orElse(DEFAULT_ERROR_MESSAGE)
                .trim();
    }
}