package com.trendy.transfer.transfer.infrastructure.oracle.adapter;

import com.trendy.transfer.transfer.application.dto.AmendTransferCommand;
import com.trendy.transfer.transfer.application.dto.AuthorizeTransferCommand;
import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitChannelTransferCommand;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import com.trendy.transfer.transfer.application.dto.TransferEntry;
import com.trendy.transfer.transfer.application.dto.TransferEvent;
import com.trendy.transfer.transfer.application.dto.TransferSearch;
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
import org.springframework.test.context.transaction.AfterTransaction;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.tuple;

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
                .returns(BigDecimal.ZERO, InternalTransfer::chargeAmount)
                .returns(MAKER, InternalTransfer::makerId);
        assertAccount(DEBIT, "1000", "250.50", "0");
        assertAccount(CREDIT, "1000", "0", "250.50");

        authorize(ref);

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

        assertError(TransferError.NOT_AWAITING_AUTHORIZATION, () -> authorize(ref));

        // A second transfer on the same day uses the same GL history row.
        authorize(adapter.submit(command("T2", ccy, "100")));
        assertAccount(DEBIT, "649.50", "0", "0");
    }

    @Test
    void repeatedRequestReturnsTheFirstTransfer() {
        createAccounts("KHR");
        String ref = adapter.submit(command("T1", "KHR", "500"));

        // Another 500 would not fit in the balance.
        assertThat(adapter.submit(command("T1", "KHR", "500"))).isEqualTo(ref);
        assertAccount(DEBIT, "1000", "500", "0");
        authorize(ref);
        assertThat(adapter.submit(command("T1", "KHR", "500"))).isEqualTo(ref);
        assertAccount(DEBIT, "500", "0", "0");
    }

    @Test
    void chargesTheDebitAccount() {
        createAccounts("KHR");
        jdbcTemplate.update("UPDATE FTTM_CHARGE SET CHARGE_AMOUNT = 10 WHERE CHARGE_CODE = 'IFCK'");
        jdbcTemplate.update("UPDATE FTTM_PRODUCT SET CHARGE_REQUIRED = 'Y', TAX_REQUIRED = 'Y' WHERE PRODUCT_CODE = 'IFTK'");

        String ref = adapter.submit(command("T1", "KHR", "100"));

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(new BigDecimal("11"), InternalTransfer::chargeAmount);
        authorize(ref);
        assertAccount(DEBIT, "889", "0", "0");
        assertAccount(CREDIT, "1100", "0", "0");
    }

    @Test
    void channelPostsSmallAmountsAtOnce() {
        createAccounts("KHR");
        String customerNo = jdbcTemplate.queryForObject(
                "SELECT CUST_NO FROM STTM_CUST_ACCOUNT WHERE CUST_AC_NO = ?", String.class, DEBIT);
        jdbcTemplate.update("""
                UPDATE FTTM_SOURCE_PREF SET AUTO_AUTH_LIMIT = 100
                WHERE SOURCE_CODE = 'MOBILE' AND PRODUCT_CODE = 'IFTK'""");

        String small = adapter.submitFromChannel(channelCommand("MOBILE", customerNo, "M1", "100"));
        String large = adapter.submitFromChannel(channelCommand("MOBILE", customerNo, "M2", "101"));

        assertThat(adapter.findByContractRefNo(small)).get()
                .returns(TransferStatus.PROCESSED, InternalTransfer::processStatus)
                .returns("MOBILE", InternalTransfer::sourceCode)
                .returns("SYSTEM", InternalTransfer::checkerId);
        assertThat(adapter.findByContractRefNo(large)).get()
                .returns(TransferStatus.CAPTURED, InternalTransfer::processStatus);
        assertAccount(DEBIT, "900", "101", "0");

        assertError(TransferError.CHANNEL_NOT_AVAILABLE,
                () -> adapter.submitFromChannel(channelCommand("ATM", customerNo, "M3", "1")));
        assertError(TransferError.ACCOUNT_NOT_FOUND,
                () -> adapter.submitFromChannel(channelCommand("MOBILE", "NOBODY", "M4", "1")));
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
                LocalDate.now().plusDays(5), null, MAKER, false, false)));
        assertError(TransferError.ACCOUNT_NOT_FOUND, () -> adapter.submit(new SubmitTransferCommand(
                "T6", BRANCH, DEBIT, "002", CREDIT, "KHR", BigDecimal.ONE, null, null, MAKER, false, false)));
        assertError(TransferError.ACCOUNT_NOT_FOUND, () -> adapter.submit(new SubmitTransferCommand(
                "T7", BRANCH, DEBIT, BRANCH, "NONE", "KHR", BigDecimal.ONE, null, null, MAKER, false, false)));
        assertError(TransferError.USER_NOT_ACTIVE, () -> adapter.submit(new SubmitTransferCommand(
                "T8", BRANCH, DEBIT, BRANCH, CREDIT, "KHR", BigDecimal.ONE, null, null, "NOBODY", false, false)));

        // Exactly the remaining amount is accepted.
        adapter.submit(command("T9", "KHR", "400"));
    }

    @Test
    void authorizationChecksTheUserAndTheAccountsAgain() {
        createAccounts("KHR");
        String ref = adapter.submit(command("T1", "KHR", "300"));

        assertError(TransferError.MAKER_CANNOT_DECIDE, () -> adapter.authorize(approval(ref, MAKER)));
        assertError(TransferError.TRANSFER_NOT_FOUND, () -> authorize("NONE"));

        jdbcTemplate.update("UPDATE STTM_CUST_ACCOUNT SET AC_STAT_FROZEN = 'Y' WHERE CUST_AC_NO = ?", CREDIT);
        assertError(TransferError.ACCOUNT_RESTRICTED, () -> authorize(ref));

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.CAPTURED, InternalTransfer::processStatus);
        assertAccount(DEBIT, "1000", "300", "0");
    }

    @Test
    void holdIsCompletedByAmendment() {
        createAccounts("KHR");
        String ref = adapter.submit(new SubmitTransferCommand(
                "T1", BRANCH, DEBIT, null, null, null, null, null, null, MAKER, false, true));

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.HOLD, InternalTransfer::processStatus)
                .returns(null, InternalTransfer::amount);
        assertAccount(DEBIT, "1000", "0", "0");

        adapter.amend(amendment(ref, "100", MAKER));
        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.CAPTURED, InternalTransfer::processStatus)
                .returns(2, InternalTransfer::versionNo);
        assertAccount(DEBIT, "1000", "100", "0");
        assertError(TransferError.NOT_THE_MAKER, () -> adapter.amend(amendment(ref, "1", CHECKER)));

        adapter.delete(ref, MAKER);
        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.CANCELLED, InternalTransfer::processStatus);
        assertAccount(DEBIT, "1000", "0", "0");
        assertError(TransferError.NOT_CHANGEABLE, () -> adapter.delete(ref, MAKER));
    }

    @Test
    void warningsAndTypedFieldsAreChecked() {
        createAccounts("KHR");
        adapter.submit(command("T1", "KHR", "10"));
        jdbcTemplate.update("""
                UPDATE FTTM_PRODUCT_PREF SET SIMILAR_DAYS = 1, REKEY_FIELDS = 'AMOUNT' WHERE PRODUCT_CODE = 'IFTK'""");

        assertError(TransferError.CONFIRMATION_REQUIRED, () -> adapter.submit(command("T2", "KHR", "10")));
        String ref = adapter.submit(new SubmitTransferCommand("T2", BRANCH, DEBIT, BRANCH, CREDIT, "KHR",
                BigDecimal.TEN, null, "Test", MAKER, true, false));

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns("AMOUNT", InternalTransfer::rekeyFields)
                .satisfies(transfer -> assertThat(transfer.openWarnings()).startsWith("FT-038"));
        assertError(TransferError.REKEY_MISMATCH, () -> adapter.authorize(
                new AuthorizeTransferCommand(ref, CHECKER, true, BigDecimal.ONE, null, null, null)));
        assertError(TransferError.CONFIRMATION_REQUIRED, () -> adapter.authorize(
                new AuthorizeTransferCommand(ref, CHECKER, false, BigDecimal.TEN, null, null, null)));
        adapter.authorize(new AuthorizeTransferCommand(ref, CHECKER, true, BigDecimal.TEN, null, null, null));
        assertAccount(DEBIT, "990", "10", "0");
    }

    @Test
    void reversalNeedsTwoUsers() {
        createAccounts("KHR");
        String ref = adapter.submit(command("T1", "KHR", "100"));
        assertError(TransferError.REVERSAL_NOT_POSSIBLE, () -> adapter.requestReversal(ref, MAKER, "Mistake", false));
        authorize(ref);

        adapter.requestReversal(ref, MAKER, "Mistake", false);
        assertThat(adapter.search(new TransferSearch(null, BRANCH, "REQUESTED", 0, 200)))
                .anySatisfy(transfer -> assertThat(transfer)
                        .returns(ref, InternalTransfer::contractRefNo)
                        .returns("Mistake", InternalTransfer::reversalReason)
                        .returns(MAKER, InternalTransfer::reversalMakerId));
        assertThat(adapter.count(BRANCH).reversalsToApprove()).isPositive();

        adapter.rejectReversal(ref, CHECKER, "No");
        adapter.requestReversal(ref, MAKER, "Mistake", false);
        adapter.approveReversal(ref, CHECKER);

        assertThat(adapter.findByContractRefNo(ref)).get()
                .returns(TransferStatus.REVERSED, InternalTransfer::processStatus)
                .returns("COMPLETED", InternalTransfer::reversalStatus);
        assertAccount(DEBIT, "1000", "0", "0");
        assertAccount(CREDIT, "1000", "0", "0");
    }

    @Test
    void readsQueuesEventsAndEntries() {
        createAccounts("KHR");
        long before = adapter.count(BRANCH).transfers().getOrDefault(TransferStatus.CAPTURED, 0L);
        String posted = adapter.submit(command("T1", "KHR", "100"));
        authorize(posted);
        String waiting = adapter.submit(command("T2", "KHR", "50"));

        assertThat(adapter.count(BRANCH).transfers()).containsEntry(TransferStatus.CAPTURED, before + 1);
        // Oldest first, so the new one is the last; a page after it is empty.
        assertThat(adapter.search(new TransferSearch(TransferStatus.CAPTURED, BRANCH, null, (int) before, 1)))
                .extracting(InternalTransfer::contractRefNo).containsExactly(waiting);
        assertThat(adapter.search(new TransferSearch(TransferStatus.CAPTURED, BRANCH, null, (int) before + 1, 1)))
                .isEmpty();
        assertThat(adapter.findEvents(posted)).extracting(TransferEvent::eventCode)
                .containsExactly("SAVE", "AUTH", "INIT", "LIQD");
        assertThat(adapter.findEntries(posted)).hasSize(2)
                .extracting(TransferEntry::accountNo, TransferEntry::drCr, TransferEntry::gl)
                .containsExactly(tuple(DEBIT, "D", false), tuple(CREDIT, "C", false));
        assertThat(adapter.findEntries(waiting)).isEmpty();
    }

    @Test
    void unknownTransferIsEmpty() {
        assertThat(adapter.findByContractRefNo("NONE")).isEmpty();
    }

    // The log of received requests is saved outside the transaction of the test.
    @AfterTransaction
    void deleteRequestLog() {
        jdbcTemplate.update("DELETE FROM GWTB_MSG_IN_LOG WHERE REQUEST_PAYLOAD LIKE '%TEST-FT-%'");
    }

    private void authorize(String contractRefNo) {
        adapter.authorize(approval(contractRefNo, CHECKER));
    }

    private static AuthorizeTransferCommand approval(String contractRefNo, String checkerId) {
        return new AuthorizeTransferCommand(contractRefNo, checkerId, false, null, null, null, null);
    }

    private static AmendTransferCommand amendment(String contractRefNo, String amount, String userId) {
        return new AmendTransferCommand(contractRefNo, BRANCH, DEBIT, BRANCH, CREDIT, "KHR",
                new BigDecimal(amount), null, "Amended", userId, false);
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
                new BigDecimal(amount), null, "Test", MAKER, false, false);
    }

    private static SubmitChannelTransferCommand channelCommand(
            String channel, String customerNo, String sourceRef, String amount) {
        return new SubmitChannelTransferCommand(channel, customerNo, sourceRef, BRANCH, DEBIT, BRANCH, CREDIT,
                "KHR", new BigDecimal(amount), "Test");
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
