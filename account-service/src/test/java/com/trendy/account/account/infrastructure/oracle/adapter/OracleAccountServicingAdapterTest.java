package com.trendy.account.account.infrastructure.oracle.adapter;

import com.trendy.account.account.application.dto.AccountClass;
import com.trendy.account.account.application.dto.AccountStatusAction;
import com.trendy.account.account.application.dto.SubmitClosureCommand;
import com.trendy.account.account.application.dto.SubmitStatusActionCommand;
import com.trendy.account.account.exception.AccountServicingError;
import com.trendy.account.account.exception.AccountServicingException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/**
 * Runs against the configured Oracle database; every change is rolled back.
 * Needs an open account without a pending request, and an active SMTB_USER.
 */
@SpringBootTest
@Transactional
class OracleAccountServicingAdapterTest {

    @Autowired
    private OracleAccountServicingAdapter adapter;

    @Autowired
    private OracleAccountClassQueryAdapter classAdapter;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    private String branchCode;
    private String accountNo;
    private String makerId;

    @BeforeEach
    void findAccountAndMaker() {
        Map<String, Object> account = jdbcTemplate.queryForMap("""
                SELECT BRANCH_CODE, CUST_AC_NO FROM STTM_CUST_ACCOUNT A
                WHERE RECORD_STAT = 'O' AND AUTH_STAT = 'A' AND AC_STAT_BLOCK = 'N'
                  AND NOT EXISTS (SELECT 1 FROM CSTM_ACCT_SERVICE_REQ R
                                  WHERE R.BRANCH_CODE = A.BRANCH_CODE
                                    AND R.CUST_AC_NO = A.CUST_AC_NO AND R.AUTH_STAT = 'U')
                FETCH FIRST 1 ROW ONLY
                """);
        branchCode = (String) account.get("BRANCH_CODE");
        accountNo = (String) account.get("CUST_AC_NO");
        makerId = jdbcTemplate.queryForObject("""
                SELECT MIN(USER_ID) FROM SMTB_USER
                WHERE USER_STATUS = 'A' AND RECORD_STAT = 'O' AND AUTH_STAT = 'A'
                """, String.class);
    }

    @Test
    void storesTheRequestAndRefusesASecondOne() {
        SubmitStatusActionCommand command = new SubmitStatusActionCommand(
                accountNo, branchCode, AccountStatusAction.BLOCK, "Test", makerId);

        String requestRefNo = adapter.submitStatusAction(command);

        assertThat(jdbcTemplate.queryForMap("""
                SELECT ACTION_CODE, AUTH_STAT, MAKER_ID FROM CSTM_ACCT_SERVICE_REQ
                WHERE REQUEST_REF_NO = ?
                """, requestRefNo))
                .containsEntry("ACTION_CODE", "BLOCK")
                .containsEntry("AUTH_STAT", "U")
                .containsEntry("MAKER_ID", makerId);

        assertThatThrownBy(() -> adapter.submitStatusAction(command))
                .isInstanceOfSatisfying(AccountServicingException.class, ex -> {
                    assertThat(ex.getError()).isEqualTo(AccountServicingError.REQUEST_ALREADY_PENDING);
                    assertThat(ex.getMessage())
                            .isEqualTo("Account already has a request waiting for authorization.");
                });
    }

    @Test
    void closureParametersReachTheRightArguments() {
        assertThatThrownBy(() -> adapter.submitClosure(new SubmitClosureCommand(
                accountNo, branchCode, "Test", accountNo, branchCode, makerId)))
                .isInstanceOfSatisfying(AccountServicingException.class, ex ->
                        assertThat(ex.getError())
                                .isEqualTo(AccountServicingError.INVALID_OFFSET_ACCOUNT));

        assertThatThrownBy(() -> adapter.submitClosure(new SubmitClosureCommand(
                accountNo, branchCode, "Test", null, null, "NOBODY")))
                .isInstanceOfSatisfying(AccountServicingException.class, ex ->
                        assertThat(ex.getError()).isEqualTo(AccountServicingError.USER_NOT_ACTIVE));
    }

    @Test
    void readsAccountClasses() {
        assertThat(classAdapter.findAll()).isNotEmpty().allSatisfy(accountClass ->
                assertThat(classAdapter.findByCode(accountClass.classCode())).contains(accountClass));
        assertThat(classAdapter.findByCode("~NONE")).isEmpty();
        assertThat(classAdapter.findAll().stream().map(AccountClass::classCode)
                .flatMap(code -> classAdapter.findCurrencies(code).stream()))
                .allSatisfy(limit -> assertThat(limit.currency()).hasSize(3));
    }
}
