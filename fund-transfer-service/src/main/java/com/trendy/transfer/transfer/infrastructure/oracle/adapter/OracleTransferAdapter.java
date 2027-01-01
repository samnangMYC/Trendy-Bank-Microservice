package com.trendy.transfer.transfer.infrastructure.oracle.adapter;

import com.trendy.transfer.transfer.application.dto.AmendTransferCommand;
import com.trendy.transfer.transfer.application.dto.AuthorizeTransferCommand;
import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitChannelTransferCommand;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import com.trendy.transfer.transfer.application.dto.TransferCounts;
import com.trendy.transfer.transfer.application.dto.TransferEntry;
import com.trendy.transfer.transfer.application.dto.TransferEvent;
import com.trendy.transfer.transfer.application.dto.TransferSearch;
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
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.function.Supplier;

/**
 * Internal transfers through GWPKS_FTSERVICE. The package and view sources are in db/oracle.
 */
@Repository
@RequiredArgsConstructor
public class OracleTransferAdapter implements TransferPort {

    // In: source ref, debit branch and account, credit branch and account, currency, amount,
    // value date, narrative, maker. Out: contract ref, error code, error text. In: accept overrides, hold.
    private static final String NEW =
            "{call GWPKS_FTSERVICE.PR_NEW(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)}";

    // In: channel, customer, source ref, debit branch and account, credit branch and account, currency,
    // amount, narrative. Out: contract ref, error code, error text.
    private static final String NEW_CHANNEL =
            "{call GWPKS_FTSERVICE.PR_NEW_CHANNEL(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)}";

    // In: contract ref, debit branch and account, credit branch and account, currency, amount, value date,
    // narrative, user. Out: error code, error text. In: accept overrides.
    private static final String AMEND =
            "{call GWPKS_FTSERVICE.PR_AMEND(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)}";

    // In: contract ref, user. Out: error code, error text.
    private static final String DELETE = "{call GWPKS_FTSERVICE.PR_DELETE(?, ?, ?, ?)}";

    // In: contract ref, checker. Out: error code, error text. In: accept overrides, and typed again:
    // amount, value date, debit account, credit account.
    private static final String AUTHORIZE = "{call GWPKS_FTSERVICE.PR_AUTHORIZE(?, ?, ?, ?, ?, ?, ?, ?, ?)}";

    // In: contract ref, checker, remarks. Out: error code, error text.
    private static final String REJECT = "{call GWPKS_FTSERVICE.PR_REJECT(?, ?, ?, ?, ?)}";

    // In: contract ref, user, reason, keep charges. Out: error code, error text.
    private static final String REQUEST_REVERSAL = "{call GWPKS_FTSERVICE.PR_REQUEST_REVERSAL(?, ?, ?, ?, ?, ?)}";

    // In: contract ref, checker. Out: error code, error text.
    private static final String APPROVE_REVERSAL = "{call GWPKS_FTSERVICE.PR_APPROVE_REVERSAL(?, ?, ?, ?)}";

    // In: contract ref, checker, remarks. Out: error code, error text.
    private static final String REJECT_REVERSAL = "{call GWPKS_FTSERVICE.PR_REJECT_REVERSAL(?, ?, ?, ?, ?)}";

    private static final String SELECT = """
            SELECT CONTRACT_REF_NO, SOURCE_REF, PRODUCT_CODE, DR_ACC_BRN, DR_ACCOUNT,
                   DR_ACCOUNT_DESC, CR_ACC_BRN, CR_ACCOUNT, CR_ACCOUNT_DESC, CCY, AMOUNT,
                   BOOK_DATE, VALUE_DATE, NARRATIVE, PROCESS_STATUS, AUTH_STAT, MAKER_ID,
                   MAKER_DT_STAMP, CHECKER_ID, CHECKER_DT_STAMP, CHECKER_REMARKS, CHARGE_AMOUNT,
                   SOURCE_CODE, BRANCH_CODE, VERSION_NO, APPROVALS_DONE, APPROVALS_REQUIRED,
                   REKEY_FIELDS, OPEN_WARNINGS, REVERSAL_STATUS, REVERSAL_REASON, REVERSAL_MAKER_ID
            FROM VW_FT_CONTRACT
            """;

    private static final String SELECT_EVENTS = """
            SELECT EVENT_SEQ_NO, EVENT_CODE, EVENT_STATUS, EVENT_DESCRIPTION, USER_ID, EVENT_DATE
            FROM VW_FT_CONTRACT_EVENT
            WHERE CONTRACT_REF_NO = ?
            ORDER BY EVENT_SEQ_NO
            """;

    private static final String SELECT_ENTRIES = """
            SELECT EVENT_SEQ_NO, ENTRY_SEQ_NO, EVENT_CODE, BRANCH_CODE, ACCOUNT_NO, CUST_GL, DRCR, AMOUNT_TAG,
                   TRN_CODE, CCY, AMOUNT, LCY_AMOUNT, BOOK_DATE, VALUE_DATE
            FROM VW_FT_CONTRACT_ENTRY
            WHERE CONTRACT_REF_NO = ?
            ORDER BY EVENT_SEQ_NO, ENTRY_SEQ_NO
            """;

    private static final String COUNT_BY_STATUS = """
            SELECT PROCESS_STATUS, COUNT(*) AS TRANSFERS
            FROM VW_FT_CONTRACT
            WHERE BRANCH_CODE = NVL(?, BRANCH_CODE)
            GROUP BY PROCESS_STATUS
            """;

    private static final String COUNT_REVERSALS = """
            SELECT COUNT(*)
            FROM VW_FT_CONTRACT
            WHERE BRANCH_CODE = NVL(?, BRANCH_CODE) AND REVERSAL_STATUS = 'REQUESTED'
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
            statement.setDate(8, toDate(command.valueDate()));
            statement.setString(9, command.narrative());
            statement.setString(10, command.makerId());
            statement.registerOutParameter(11, Types.VARCHAR);
            statement.setString(14, yesNo(command.acceptOverrides()));
            statement.setString(15, yesNo(command.hold()));
            execute(statement, 12);
            return statement.getString(11);
        });
    }

    @Override
    public String submitFromChannel(SubmitChannelTransferCommand command) {
        return call(NEW_CHANNEL, statement -> {
            statement.setString(1, command.channel());
            statement.setString(2, command.customerNo());
            statement.setString(3, command.sourceRef());
            statement.setString(4, command.drAccBrn());
            statement.setString(5, command.drAccount());
            statement.setString(6, command.crAccBrn());
            statement.setString(7, command.crAccount());
            statement.setString(8, command.ccy());
            statement.setBigDecimal(9, command.amount());
            statement.setString(10, command.narrative());
            statement.registerOutParameter(11, Types.VARCHAR);
            execute(statement, 12);
            return statement.getString(11);
        });
    }

    @Override
    public void amend(AmendTransferCommand command) {
        call(AMEND, statement -> {
            statement.setString(1, command.contractRefNo());
            statement.setString(2, command.drAccBrn());
            statement.setString(3, command.drAccount());
            statement.setString(4, command.crAccBrn());
            statement.setString(5, command.crAccount());
            statement.setString(6, command.ccy());
            statement.setBigDecimal(7, command.amount());
            statement.setDate(8, toDate(command.valueDate()));
            statement.setString(9, command.narrative());
            statement.setString(10, command.userId());
            statement.setString(13, yesNo(command.acceptOverrides()));
            execute(statement, 11);
            return null;
        });
    }

    @Override
    public void delete(String contractRefNo, String userId) {
        run(DELETE, contractRefNo, userId);
    }

    @Override
    public void authorize(AuthorizeTransferCommand command) {
        call(AUTHORIZE, statement -> {
            statement.setString(1, command.contractRefNo());
            statement.setString(2, command.checkerId());
            statement.setString(5, yesNo(command.acceptOverrides()));
            statement.setBigDecimal(6, command.amount());
            statement.setDate(7, toDate(command.valueDate()));
            statement.setString(8, command.drAccount());
            statement.setString(9, command.crAccount());
            execute(statement, 3);
            return null;
        });
    }

    @Override
    public void reject(String contractRefNo, String checkerId, String remarks) {
        run(REJECT, contractRefNo, checkerId, remarks);
    }

    @Override
    public void requestReversal(String contractRefNo, String userId, String reason, boolean keepCharges) {
        run(REQUEST_REVERSAL, contractRefNo, userId, reason, yesNo(keepCharges));
    }

    @Override
    public void approveReversal(String contractRefNo, String checkerId) {
        run(APPROVE_REVERSAL, contractRefNo, checkerId);
    }

    @Override
    public void rejectReversal(String contractRefNo, String checkerId, String remarks) {
        run(REJECT_REVERSAL, contractRefNo, checkerId, remarks);
    }

    @Override
    public Optional<InternalTransfer> findByContractRefNo(String contractRefNo) {
        return read(() -> jdbcTemplate.query(SELECT + "WHERE CONTRACT_REF_NO = ?",
                OracleTransferAdapter::mapTransfer, contractRefNo)).stream().findFirst();
    }

    @Override
    public List<InternalTransfer> search(TransferSearch search) {
        List<String> conditions = new ArrayList<>();
        List<Object> values = new ArrayList<>();
        if (search.status() != null) {
            conditions.add("PROCESS_STATUS = ?");
            values.add(search.status().name());
        }
        if (search.branchCode() != null) {
            conditions.add("BRANCH_CODE = ?");
            values.add(search.branchCode());
        }
        if (search.reversalStatus() != null) {
            conditions.add("REVERSAL_STATUS = ?");
            values.add(search.reversalStatus());
        }
        values.add((long) search.page() * search.size());
        values.add(search.size());

        String sql = SELECT + (conditions.isEmpty() ? "" : "WHERE " + String.join(" AND ", conditions))
                + " ORDER BY MAKER_DT_STAMP, CONTRACT_REF_NO OFFSET ? ROWS FETCH NEXT ? ROWS ONLY";
        return read(() -> jdbcTemplate.query(sql, OracleTransferAdapter::mapTransfer, values.toArray()));
    }

    @Override
    public TransferCounts count(String branchCode) {
        return read(() -> {
            Map<TransferStatus, Long> transfers = new EnumMap<>(TransferStatus.class);
            jdbcTemplate.query(COUNT_BY_STATUS, rs -> {
                transfers.put(TransferStatus.valueOf(rs.getString("PROCESS_STATUS")), rs.getLong("TRANSFERS"));
            }, branchCode);
            return new TransferCounts(transfers,
                    jdbcTemplate.queryForObject(COUNT_REVERSALS, Long.class, branchCode));
        });
    }

    @Override
    public List<TransferEvent> findEvents(String contractRefNo) {
        return read(() -> jdbcTemplate.query(SELECT_EVENTS, (rs, rowNum) -> new TransferEvent(
                rs.getInt("EVENT_SEQ_NO"),
                rs.getString("EVENT_CODE"),
                rs.getString("EVENT_STATUS"),
                rs.getString("EVENT_DESCRIPTION"),
                rs.getString("USER_ID"),
                toLocalDateTime(rs.getTimestamp("EVENT_DATE"))), contractRefNo));
    }

    @Override
    public List<TransferEntry> findEntries(String contractRefNo) {
        return read(() -> jdbcTemplate.query(SELECT_ENTRIES, (rs, rowNum) -> new TransferEntry(
                rs.getInt("EVENT_SEQ_NO"),
                rs.getInt("ENTRY_SEQ_NO"),
                rs.getString("EVENT_CODE"),
                rs.getString("BRANCH_CODE"),
                rs.getString("ACCOUNT_NO"),
                "G".equals(rs.getString("CUST_GL")),
                rs.getString("DRCR"),
                rs.getString("AMOUNT_TAG"),
                rs.getString("TRN_CODE"),
                rs.getString("CCY"),
                rs.getBigDecimal("AMOUNT"),
                rs.getBigDecimal("LCY_AMOUNT"),
                toLocalDate(rs.getDate("BOOK_DATE")),
                toLocalDate(rs.getDate("VALUE_DATE"))), contractRefNo));
    }

    private static <T> T read(Supplier<T> query) {
        try {
            return query.get();
        } catch (DataAccessException ex) {
            throw new CoreBankingIntegrationException("Failed to read FLEXCUBE transfers", ex);
        }
    }

    // For procedures with only text parameters before the error code and text.
    private void run(String sql, String... values) {
        call(sql, statement -> {
            for (int i = 0; i < values.length; i++) {
                statement.setString(i + 1, values[i]);
            }
            execute(statement, values.length + 1);
            return null;
        });
    }

    private <T> T call(String sql, CallableStatementCallback<T> callback) {
        try {
            return jdbcTemplate.execute(sql, callback);
        } catch (DataAccessException ex) {
            throw new CoreBankingIntegrationException("Failed to call GWPKS_FTSERVICE", ex);
        }
    }

    // The error text always follows the error code. The package has already undone its own changes when
    // it returns a code.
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
                            "GWPKS_FTSERVICE returned " + code + ": " + message));
        }
    }

    private static InternalTransfer mapTransfer(ResultSet rs, int rowNum) throws SQLException {
        return new InternalTransfer(
                rs.getString("CONTRACT_REF_NO"),
                rs.getString("SOURCE_CODE"),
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
                rs.getBigDecimal("CHARGE_AMOUNT"),
                toLocalDate(rs.getDate("BOOK_DATE")),
                toLocalDate(rs.getDate("VALUE_DATE")),
                rs.getString("NARRATIVE"),
                TransferStatus.valueOf(rs.getString("PROCESS_STATUS")),
                rs.getString("AUTH_STAT"),
                rs.getString("MAKER_ID"),
                toLocalDateTime(rs.getTimestamp("MAKER_DT_STAMP")),
                rs.getString("CHECKER_ID"),
                toLocalDateTime(rs.getTimestamp("CHECKER_DT_STAMP")),
                rs.getString("CHECKER_REMARKS"),
                rs.getString("BRANCH_CODE"),
                rs.getInt("VERSION_NO"),
                rs.getInt("APPROVALS_DONE"),
                rs.getInt("APPROVALS_REQUIRED"),
                rs.getString("REKEY_FIELDS"),
                rs.getString("OPEN_WARNINGS"),
                rs.getString("REVERSAL_STATUS"),
                rs.getString("REVERSAL_REASON"),
                rs.getString("REVERSAL_MAKER_ID")
        );
    }

    private static String yesNo(boolean value) {
        return value ? "Y" : "N";
    }

    private static Date toDate(LocalDate date) {
        return date == null ? null : Date.valueOf(date);
    }

    private static LocalDate toLocalDate(Date date) {
        return date == null ? null : date.toLocalDate();
    }

    private static LocalDateTime toLocalDateTime(Timestamp timestamp) {
        return timestamp == null ? null : timestamp.toLocalDateTime();
    }
}
