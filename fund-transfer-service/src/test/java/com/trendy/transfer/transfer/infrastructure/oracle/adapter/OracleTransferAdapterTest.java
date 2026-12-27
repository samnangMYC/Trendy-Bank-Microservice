package com.trendy.transfer.transfer.infrastructure.oracle.adapter;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import com.trendy.transfer.transfer.application.dto.TransferStatus;
import com.trendy.transfer.transfer.exception.TransferError;
import com.trendy.transfer.transfer.exception.TransferException;
import org.assertj.core.api.ThrowableAssert.ThrowingCallable;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/**
 * Runs against the configured Oracle database; every change is rolled back.
 * Needs DB_PASSWORD, the db/oracle scripts, an open account in branch 001 for each currency
 * used, and the users LABMAKER and LABCHECKER.
 */
@SpringBootTest
@Transactional
class OracleTransferAdapterTest {

    private static final String BRANCH = "001";
    private static final String DEBIT = "TEST-FT-DEBIT";
    private static final String CREDIT = "TEST-FT-CREDIT";
    private static final String MAKER = "LABMAKER";
    private static final String CHECKER = "LABCHECKER";

    @Autowired
    private OracleTransferAdapter adapter;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @ParameterizedTest
    @ValueSource(strings = {"KHR", "USD"})
    void postsOnlyAfterAuthorization(String ccy) {
        createAccounts(ccy);

        String ref = adapter.submit(command("T1", ccy, "250.50"));

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.CAPTURED, InternalTransfer::processStatus)
                .returns("T1", InternalTransfer::sourceRef)
                .returns(MAKER, InternalTransfer::makerId);
        assertAccount(DEBIT, "1000", "250.50", "0");
        assertAccount(CREDIT, "1000", "0", "250.50");

        adapter.authorize(ref, CHECKER);

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.PROCESSED, InternalTransfer::processStatus)
                .returns(CHECKER, InternalTransfer::checkerId);
        assertAccount(DEBIT, "749.50", "0", "0");
        assertAccount(CREDIT, "1250.50", "0", "0");
        assertThat(number("""
                SELECT SUM(CASE DRCR_IND WHEN 'D' THEN LCY_AMOUNT ELSE -LCY_AMOUNT END)
                FROM ACTB_DAILY_LOG WHERE TRN_REF_NO = ?""", ref)).isZero();
        assertThat(number("""
                SELECT SUM(CASE DR_CR WHEN 'D' THEN LCY_AMOUNT ELSE -LCY_AMOUNT END)
                FROM GLTB_JOURNAL_DETAIL WHERE REFERENCE_NO = ?""", ref)).isZero();

        assertError(TransferError.NOT_AWAITING_AUTHORIZATION, () -> adapter.authorize(ref, CHECKER));

        // A second transfer on the same day uses the same GL history row.
        adapter.authorize(adapter.submit(command("T2", ccy, "100")), CHECKER);
        assertAccount(DEBIT, "649.50", "0", "0");
    }

    @Test
    void rejectReleasesTheHold() {
        createAccounts("KHR");
        String ref = adapter.submit(command("T1", "KHR", "300"));

        adapter.reject(ref, CHECKER, "Wrong account");

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.REJECTED, InternalTransfer::processStatus)
                .returns("Wrong account", InternalTransfer::checkerRemarks);
        assertAccount(DEBIT, "1000", "0", "0");
        assertAccount(CREDIT, "1000", "0", "0");
    }

    @Test
    void refusesInvalidTransfers() {
        createAccounts("KHR");
        adapter.submit(command("T1", "KHR", "500"));

        assertError(TransferError.DUPLICATE_SOURCE_REF, () -> adapter.submit(command("T1", "KHR", "1")));
        // 1000 less 500 held and a minimum balance of 100 leaves 400.
        assertError(TransferError.INSUFFICIENT_BALANCE, () -> adapter.submit(command("T2", "KHR", "400.01")));
        assertError(TransferError.CURRENCY_MISMATCH, () -> adapter.submit(command("T3", "USD", "1")));
        assertError(TransferError.CURRENCY_NOT_SUPPORTED, () -> adapter.submit(command("T4", "THB", "1")));
        assertError(TransferError.INVALID_VALUE_DATE, () -> adapter.submit(new SubmitTransferCommand(
                "T5", BRANCH, DEBIT, BRANCH, CREDIT, "KHR", BigDecimal.ONE,
                LocalDate.now().plusDays(5), null, MAKER)));
        assertError(TransferError.DIFFERENT_BRANCHES, () -> adapter.submit(new SubmitTransferCommand(
                "T6", BRANCH, DEBIT, "002", CREDIT, "KHR", BigDecimal.ONE, null, null, MAKER)));
        assertError(TransferError.ACCOUNT_NOT_FOUND, () -> adapter.submit(new SubmitTransferCommand(
                "T7", BRANCH, DEBIT, BRANCH, "NONE", "KHR", BigDecimal.ONE, null, null, MAKER)));
        assertError(TransferError.USER_NOT_ACTIVE, () -> adapter.submit(new SubmitTransferCommand(
                "T8", BRANCH, DEBIT, BRANCH, CREDIT, "KHR", BigDecimal.ONE, null, null, "NOBODY")));

        // Exactly the remaining amount is accepted.
        adapter.submit(command("T9", "KHR", "400"));
    }

    @Test
    void authorizationChecksTheUserAndTheAccountsAgain() {
        createAccounts("KHR");
        String ref = adapter.submit(command("T1", "KHR", "300"));

        assertError(TransferError.MAKER_CANNOT_DECIDE, () -> adapter.authorize(ref, MAKER));
        assertError(TransferError.TRANSFER_NOT_FOUND, () -> adapter.authorize("NONE", CHECKER));

        jdbcTemplate.update("UPDATE STTM_CUST_ACCOUNT SET AC_STAT_FROZEN = 'Y' WHERE CUST_AC_NO = ?", CREDIT);
        assertError(TransferError.ACCOUNT_RESTRICTED, () -> adapter.authorize(ref, CHECKER));

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.CAPTURED, InternalTransfer::processStatus);
        assertAccount(DEBIT, "1000", "300", "0");
    }

    @Test
    void unknownTransferIsEmpty() {
        assertThat(adapter.findByContractRefNo("NONE")).isEmpty();
    }

    // Two copies of an existing account, each with a balance of 1000 and a minimum of 100.
    private void createAccounts(String ccy) {
        for (String accountNo : new String[]{DEBIT, CREDIT}) {
            jdbcTemplate.update("""
                    DECLARE
                        A STTM_CUST_ACCOUNT%ROWTYPE;
                    BEGIN
                        SELECT * INTO A FROM STTM_CUST_ACCOUNT
                         WHERE BRANCH_CODE = ? AND CCY = ? AND RECORD_STAT = 'O' AND AUTH_STAT = 'A'
                           AND CUST_AC_NO NOT LIKE 'TEST-FT-%' AND ROWNUM = 1;
                        A.CUST_AC_NO := ?;
                        A.ACY_CURR_BALANCE := 1000;
                        A.ACY_AVL_BAL := 1000;
                        A.MIN_REQD_BAL := 100;
                        A.ACY_UNAUTH_DR := 0;
                        A.ACY_UNAUTH_CR := 0;
                        INSERT INTO STTM_CUST_ACCOUNT VALUES A;
                    END;
                    """, BRANCH, ccy, accountNo);
        }
    }

    private static SubmitTransferCommand command(String sourceRef, String ccy, String amount) {
        return new SubmitTransferCommand(sourceRef, BRANCH, DEBIT, BRANCH, CREDIT, ccy,
                new BigDecimal(amount), null, "Test", MAKER);
    }

    private void assertAccount(String accountNo, String balance, String heldDebit, String heldCredit) {
        assertThat(jdbcTemplate.queryForMap("""
                SELECT ACY_CURR_BALANCE, ACY_AVL_BAL, ACY_UNAUTH_DR, ACY_UNAUTH_CR
                FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = ?""", accountNo).values())
                .usingElementComparator((a, b) -> ((BigDecimal) a).compareTo((BigDecimal) b))
                .containsExactly(new BigDecimal(balance), new BigDecimal(balance),
                        new BigDecimal(heldDebit), new BigDecimal(heldCredit));
    }

    private BigDecimal number(String sql, String ref) {
        return jdbcTemplate.queryForObject(sql, BigDecimal.class, ref);
    }

    private static void assertError(TransferError error, ThrowingCallable call) {
        assertThatThrownBy(call).isInstanceOfSatisfying(TransferException.class,
                ex -> assertThat(ex.getError()).isEqualTo(error));
    }
}
