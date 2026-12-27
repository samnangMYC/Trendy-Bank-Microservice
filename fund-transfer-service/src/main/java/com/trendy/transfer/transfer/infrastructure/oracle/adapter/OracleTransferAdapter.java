package com.trendy.transfer.transfer.infrastructure.oracle.adapter;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import com.trendy.transfer.transfer.application.dto.TransferStatus;
import com.trendy.transfer.transfer.exception.CoreBankingIntegrationException;
import com.trendy.transfer.transfer.exception.TransferError;
import com.trendy.transfer.transfer.exception.TransferException;
import com.trendy.transfer.transfer.port.out.TransferPort;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.CallableStatementCallback;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.CallableStatement;
import java.sql.Date;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.sql.Types;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Optional;

/**
 * Internal transfers through FTPKS_FTDTRONL_WS. The package and view sources are in db/oracle.
 */
@Repository
@RequiredArgsConstructor
public class OracleTransferAdapter implements TransferPort {

    // In: source ref, debit branch and account, credit branch and account, currency, amount,
    // value date, narrative, maker. Out: contract ref, error code, error text.
    private static final String NEW =
            "{call FTPKS_FTDTRONL_WS.PR_NEW(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)}";

    // In: contract ref, checker. Out: error code, error text.
    private static final String AUTHORIZE = "{call FTPKS_FTDTRONL_WS.PR_AUTHORIZE(?, ?, ?, ?)}";

    // In: contract ref, checker, remarks. Out: error code, error text.
    private static final String REJECT = "{call FTPKS_FTDTRONL_WS.PR_REJECT(?, ?, ?, ?, ?)}";

    private static final String SELECT = """
            SELECT CONTRACT_REF_NO, SOURCE_REF, PRODUCT_CODE, DR_ACC_BRN, DR_ACCOUNT,
                   DR_ACCOUNT_DESC, CR_ACC_BRN, CR_ACCOUNT, CR_ACCOUNT_DESC, CCY, AMOUNT,
                   BOOK_DATE, VALUE_DATE, NARRATIVE, PROCESS_STATUS, AUTH_STAT, MAKER_ID,
                   MAKER_DT_STAMP, CHECKER_ID, CHECKER_DT_STAMP, CHECKER_REMARKS
            FROM VW_FT_CONTRACT
            WHERE CONTRACT_REF_NO = ?
            """;

    private final JdbcTemplate jdbcTemplate;

    @Override
    public String submit(SubmitTransferCommand command) {
        return call(NEW, statement -> {
            statement.setString(1, command.sourceRef());
            statement.setString(2, command.drAccBrn());
            statement.setString(3, command.drAccount());
            statement.setString(4, command.crAccBrn());
            statement.setString(5, command.crAccount());
            statement.setString(6, command.ccy());
            statement.setBigDecimal(7, command.amount());
            statement.setDate(8, command.valueDate() == null ? null : Date.valueOf(command.valueDate()));
            statement.setString(9, command.narrative());
            statement.setString(10, command.makerId());
            statement.registerOutParameter(11, Types.VARCHAR);
            execute(statement, 12);
            return statement.getString(11);
        });
    }

    @Override
    public void authorize(String contractRefNo, String checkerId) {
        call(AUTHORIZE, statement -> {
            statement.setString(1, contractRefNo);
            statement.setString(2, checkerId);
            execute(statement, 3);
            return null;
        });
    }

    @Override
    public void reject(String contractRefNo, String checkerId, String remarks) {
        call(REJECT, statement -> {
            statement.setString(1, contractRefNo);
            statement.setString(2, checkerId);
            statement.setString(3, remarks);
            execute(statement, 4);
            return null;
        });
    }

    @Override
    public Optional<InternalTransfer> findByContractRefNo(String contractRefNo) {
        try {
            return jdbcTemplate.query(SELECT, OracleTransferAdapter::mapTransfer, contractRefNo)
                    .stream().findFirst();
        } catch (DataAccessException ex) {
            throw new CoreBankingIntegrationException("Failed to read FLEXCUBE transfer", ex);
        }
    }

    private <T> T call(String sql, CallableStatementCallback<T> callback) {
        try {
            return jdbcTemplate.execute(sql, callback);
        } catch (DataAccessException ex) {
            throw new CoreBankingIntegrationException("Failed to call FTPKS_FTDTRONL_WS", ex);
        }
    }

    // The error code and text are always the last two parameters. The package has already
    // undone its own changes when it returns a code.
    private static void execute(CallableStatement statement, int errorCodeIndex) throws SQLException {
        statement.registerOutParameter(errorCodeIndex, Types.VARCHAR);
        statement.registerOutParameter(errorCodeIndex + 1, Types.VARCHAR);
        statement.execute();

        String code = statement.getString(errorCodeIndex);
        if (code != null) {
            String message = statement.getString(errorCodeIndex + 1);
            throw TransferError.fromCode(code)
                    .<RuntimeException>map(error -> new TransferException(error, message))
                    .orElseGet(() -> new CoreBankingIntegrationException(
                            "FTPKS_FTDTRONL_WS returned " + code + ": " + message));
        }
    }

    private static InternalTransfer mapTransfer(ResultSet rs, int rowNum) throws SQLException {
        return new InternalTransfer(
                rs.getString("CONTRACT_REF_NO"),
                rs.getString("SOURCE_REF"),
                rs.getString("PRODUCT_CODE"),
                rs.getString("DR_ACC_BRN"),
                rs.getString("DR_ACCOUNT"),
                rs.getString("DR_ACCOUNT_DESC"),
                rs.getString("CR_ACC_BRN"),
                rs.getString("CR_ACCOUNT"),
                rs.getString("CR_ACCOUNT_DESC"),
                rs.getString("CCY"),
                rs.getBigDecimal("AMOUNT"),
                toLocalDate(rs.getDate("BOOK_DATE")),
                toLocalDate(rs.getDate("VALUE_DATE")),
                rs.getString("NARRATIVE"),
                TransferStatus.valueOf(rs.getString("PROCESS_STATUS")),
                rs.getString("AUTH_STAT"),
                rs.getString("MAKER_ID"),
                toLocalDateTime(rs.getTimestamp("MAKER_DT_STAMP")),
                rs.getString("CHECKER_ID"),
                toLocalDateTime(rs.getTimestamp("CHECKER_DT_STAMP")),
                rs.getString("CHECKER_REMARKS")
        );
    }

    private static LocalDate toLocalDate(Date date) {
        return date == null ? null : date.toLocalDate();
    }

    private static LocalDateTime toLocalDateTime(Timestamp timestamp) {
        return timestamp == null ? null : timestamp.toLocalDateTime();
    }
}
