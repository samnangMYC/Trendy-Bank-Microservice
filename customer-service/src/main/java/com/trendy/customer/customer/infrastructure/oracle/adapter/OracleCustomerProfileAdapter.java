package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.customer.application.dto.CustomerProfile.KycInformation;
import com.trendy.customer.customer.application.dto.CustomerProfile.PendingRequest;
import com.trendy.customer.customer.application.dto.CustomerProfile.RecordStatus;
import com.trendy.customer.customer.application.dto.CustomerProfile.Relationship;
import com.trendy.customer.customer.application.port.out.CustomerProfilePort;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static com.trendy.customer.customer.infrastructure.oracle.mapper.OracleColumns.flag;
import static com.trendy.customer.customer.infrastructure.oracle.mapper.OracleColumns.status;

@Repository
@RequiredArgsConstructor
public class OracleCustomerProfileAdapter implements CustomerProfilePort {

    private final NamedParameterJdbcTemplate jdbcTemplate;

    @Override
    public Optional<RecordStatus> findStatus(String customerNo) {
        return query("""
                SELECT RECORD_STAT, AUTH_STAT, FROZEN, DECEASED, WHEREABOUTS_UNKNOWN,
                       MOD_NO, MAKER_ID, MAKER_DT_STAMP, CHECKER_ID, CHECKER_DT_STAMP
                  FROM VW_CUSTOMER_SEARCH
                 WHERE CUSTOMER_NO = :customerNo
                """, customerNo, (rs, row) -> new RecordStatus(
                status(rs),
                flag(rs, "FROZEN"),
                flag(rs, "DECEASED"),
                flag(rs, "WHEREABOUTS_UNKNOWN"),
                rs.getInt("MOD_NO"),
                rs.getString("MAKER_ID"),
                rs.getObject("MAKER_DT_STAMP", LocalDateTime.class),
                rs.getString("CHECKER_ID"),
                rs.getObject("CHECKER_DT_STAMP", LocalDateTime.class))).stream().findFirst();
    }

    @Override
    public Optional<KycInformation> findKyc(String customerNo) {
        return query("""
                SELECT ACC_PURPOSE, KYC_COMMENTS, KYC_NXT_REVIEW_DATE, AUTH_STAT
                  FROM VW_CUSTOMER_KYC
                 WHERE CUSTOMER_NO = :customerNo
                """, customerNo, (rs, row) -> new KycInformation(
                rs.getString("ACC_PURPOSE"),
                rs.getString("KYC_COMMENTS"),
                rs.getObject("KYC_NXT_REVIEW_DATE", LocalDate.class),
                "A".equals(rs.getString("AUTH_STAT")))).stream().findFirst();
    }

    @Override
    public List<Relationship> findRelationships(String customerNo) {
        return query("""
                SELECT RELATED_CUSTOMER_NO, RELATED_CUSTOMER_NAME, RELATIONSHIP, EFFECTIVE_DATE, EXPIRY_DATE
                  FROM VW_CUSTOMER_RELATION
                 WHERE CUSTOMER_NO = :customerNo
                 ORDER BY RELATED_CUSTOMER_NO, RELATIONSHIP
                """, customerNo, (rs, row) -> new Relationship(
                rs.getString("RELATED_CUSTOMER_NO"),
                rs.getString("RELATED_CUSTOMER_NAME"),
                rs.getString("RELATIONSHIP"),
                rs.getObject("EFFECTIVE_DATE", LocalDate.class),
                rs.getObject("EXPIRY_DATE", LocalDate.class)));
    }

    @Override
    public Optional<PendingRequest> findPendingRequest(String customerNo) {
        return query("""
                SELECT REQUEST_REF_NO, ACTION_CODE, REASON, MAKER_ID, MAKER_DT_STAMP
                  FROM VW_CUSTOMER_PENDING_REQUEST
                 WHERE CUSTOMER_NO = :customerNo
                """, customerNo, (rs, row) -> new PendingRequest(
                rs.getString("REQUEST_REF_NO"),
                rs.getString("ACTION_CODE"),
                rs.getString("REASON"),
                rs.getString("MAKER_ID"),
                rs.getObject("MAKER_DT_STAMP", LocalDateTime.class))).stream().findFirst();
    }

    private <T> List<T> query(String sql, String customerNo, RowMapper<T> mapper) {
        return jdbcTemplate.query(sql, Map.of("customerNo", customerNo), mapper);
    }
}
