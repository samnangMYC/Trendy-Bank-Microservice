package com.trendy.account.account.infrastructure.oracle.adapter;

import com.trendy.account.account.application.dto.AccountSearchResult;
import com.trendy.account.account.application.dto.AccountStatus;
import com.trendy.account.account.application.dto.AccountSummary;
import com.trendy.account.account.application.dto.SearchAccountsQuery;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Read-only checks against the configured Oracle database, which must
 * contain the account views and VW_CUSTOMER_SEARCH.
 */
@SpringBootTest
class OracleAccountQueryAdapterTest {

    @Autowired
    private OracleAccountQueryAdapter adapter;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @Test
    void returnsEveryAccountExactlyOnce() {
        Long accounts = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM STTM_CUST_ACCOUNT", Long.class);

        AccountSearchResult result = adapter.search(
                new SearchAccountsQuery(null, null, null, null, null, null, 0, 100));

        assertThat(result.totalElements()).isEqualTo(accounts);
        assertThat(result.content()).hasSize((int) Math.min(accounts, 100));
    }

    @ParameterizedTest
    @EnumSource(AccountStatus.class)
    void filtersByStatus(AccountStatus status) {
        AccountSearchResult result = adapter.search(
                new SearchAccountsQuery(null, null, null, null, null, status, 0, 100));

        assertThat(result.content())
                .extracting(AccountSummary::status)
                .allMatch(status::equals);
    }

    @Test
    void combinesAllFilters() {
        AccountSearchResult result = adapter.search(new SearchAccountsQuery(
                "NO%SUCH_ACCOUNT!", "0", "000", "NONE", "USD", AccountStatus.ACTIVE, 0, 20));

        assertThat(result.totalElements()).isZero();
        assertThat(result.content()).isEmpty();
    }

    @Test
    void readsDetailsAndBalanceOfEveryAccount() {
        List<Map<String, Object>> rows = jdbcTemplate.queryForList("""
                SELECT BRANCH_CODE, CUST_AC_NO, CUST_NO, ACY_CURR_BALANCE, ACY_AVL_BAL
                FROM STTM_CUST_ACCOUNT
                FETCH FIRST 50 ROWS ONLY
                """);

        assertThat(rows).isNotEmpty().allSatisfy(row -> {
            String accountNo = (String) row.get("CUST_AC_NO");
            String branchCode = (String) row.get("BRANCH_CODE");

            assertThat(adapter.findDetails(accountNo, branchCode)).singleElement()
                    .satisfies(details -> {
                        assertThat(details.accountNo()).isEqualTo(accountNo);
                        assertThat(details.customerNo()).isEqualTo(row.get("CUST_NO"));
                    });
            assertThat(adapter.findBalances(accountNo, branchCode)).singleElement()
                    .satisfies(balance -> {
                        assertThat(balance.currentBalance())
                                .isEqualByComparingTo((BigDecimal) row.get("ACY_CURR_BALANCE"));
                        assertThat(balance.availableBalance())
                                .isEqualByComparingTo((BigDecimal) row.get("ACY_AVL_BAL"));
                    });
            assertThat(adapter.findDetails(accountNo, null)).isNotEmpty();
            assertThat(adapter.customerExists((String) row.get("CUST_NO"))).isTrue();
        });
    }

    @Test
    void unknownKeysMatchNothing() {
        assertThat(adapter.findDetails("NO-SUCH-ACCOUNT", null)).isEmpty();
        assertThat(adapter.findBalances("NO-SUCH-ACCOUNT", "000")).isEmpty();
        assertThat(adapter.customerExists("NONE")).isFalse();
    }
}
