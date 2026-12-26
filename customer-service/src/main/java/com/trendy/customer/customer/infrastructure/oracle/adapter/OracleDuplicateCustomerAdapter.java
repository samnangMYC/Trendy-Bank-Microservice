package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.customer.application.dto.DuplicateCheckQuery;
import com.trendy.customer.customer.application.dto.DuplicateCriterion;
import com.trendy.customer.customer.application.dto.DuplicateMatch;
import com.trendy.customer.customer.application.dto.DuplicateMatch.Strength;
import com.trendy.customer.customer.application.port.out.DuplicateCustomerPort;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Date;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.EnumMap;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

import static com.trendy.customer.customer.application.dto.DuplicateCriterion.*;
import static com.trendy.customer.customer.infrastructure.oracle.mapper.OracleColumns.flag;
import static com.trendy.customer.customer.infrastructure.oracle.mapper.OracleColumns.status;

@Repository
@RequiredArgsConstructor
public class OracleDuplicateCustomerAdapter implements DuplicateCustomerPort {

    private static final int MAX_MATCHES = 50;

    private final NamedParameterJdbcTemplate jdbcTemplate;

    @Override
    public List<DuplicateMatch> findDuplicates(DuplicateCheckQuery query) {

        Map<DuplicateCriterion, String> conditions = conditions(query);

        // One Y/N column per criterion tells which of them matched.
        String flags = conditions.entrySet().stream()
                .map(e -> "CASE WHEN " + e.getValue() + " THEN 'Y' ELSE 'N' END AS " + e.getKey())
                .collect(Collectors.joining(", "));
        String strongest = conditions.keySet().stream()
                .map(c -> "DECODE(" + c + ", 'Y', " + (c.isIdentifying() ? 100 : 1) + ", 0)")
                .collect(Collectors.joining(" + "));

        var params = new MapSqlParameterSource()
                .addValue("name", query.name())
                .addValue("dateOfBirth", query.dateOfBirth() == null ? null : Date.valueOf(query.dateOfBirth()))
                .addValue("nationalId", query.nationalId())
                .addValue("passportNo", query.passportNo())
                .addValue("uniqueId", query.uniqueIdValue())
                .addValue("incorporationNo", query.incorporationNo())
                .addValue("mobileNumber", query.mobileNumber())
                .addValue("email", query.email())
                .addValue("max", MAX_MATCHES);

        return jdbcTemplate.query(
                "SELECT * FROM (SELECT CUSTOMER_NO, NVL(FULL_NAME, CUSTOMER_NAME1) AS DISPLAY_NAME,"
                        + " CUSTOMER_TYPE, RECORD_STAT, AUTH_STAT, FROZEN, DECEASED, " + flags
                        + " FROM VW_CUSTOMER_SEARCH WHERE " + String.join(" OR ", conditions.values())
                        + ") ORDER BY " + strongest + " DESC, CUSTOMER_NO"
                        + " FETCH FIRST :max ROWS ONLY",
                params,
                (rs, row) -> mapMatch(rs, conditions.keySet()));
    }

    private static Map<DuplicateCriterion, String> conditions(DuplicateCheckQuery query) {
        Map<DuplicateCriterion, String> conditions = new EnumMap<>(DuplicateCriterion.class);

        if (query.nationalId() != null)
            conditions.put(NATIONAL_ID, number("P_NATIONAL_ID") + " = :nationalId");
        if (query.passportNo() != null)
            conditions.put(PASSPORT_NO, number("P_PASSPORT_NO") + " = :passportNo");
        if (query.uniqueIdValue() != null)
            conditions.put(UNIQUE_ID, number("UNIQUE_ID_VALUE") + " = :uniqueId");
        if (query.incorporationNo() != null)
            conditions.put(INCORPORATION_NO, number("CO_INCORPORATION_NO") + " = :incorporationNo");
        if (query.mobileNumber() != null)
            conditions.put(MOBILE_NUMBER,
                    "LTRIM(REGEXP_REPLACE(P_MOBILE_NUMBER, '[^0-9]'), '0') = :mobileNumber");
        if (query.email() != null)
            conditions.put(EMAIL, "UPPER(TRIM(P_E_MAIL)) = :email");

        // Many people share a name, so for them it counts only together with the date of birth.
        if (query.name() != null && query.dateOfBirth() != null) {
            conditions.put(NAME_AND_DATE_OF_BIRTH, "(P_DATE_OF_BIRTH = :dateOfBirth AND :name IN ("
                    + String.join(", ", name("CUSTOMER_NAME1"), name("FULL_NAME"),
                            name("P_FIRST_NAME || ' ' || P_LAST_NAME"),
                            name("P_LAST_NAME || ' ' || P_FIRST_NAME")) + "))");
        } else if (query.name() != null) {
            conditions.put(COMPANY_NAME, "(CUSTOMER_TYPE = 'C' AND :name IN ("
                    + name("CUSTOMER_NAME1") + ", " + name("FULL_NAME") + "))");
        }
        return conditions;
    }

    // Same normalization as CheckDuplicateCustomersService.
    private static String number(String column) {
        return "UPPER(REGEXP_REPLACE(" + column + ", '[^[:alnum:]]'))";
    }

    private static String name(String expression) {
        return "UPPER(TRIM(REGEXP_REPLACE(" + expression + ", '[[:space:]]+', ' ')))";
    }

    private static DuplicateMatch mapMatch(ResultSet rs, Set<DuplicateCriterion> criteria)
            throws SQLException {

        Set<DuplicateCriterion> matchedOn = EnumSet.noneOf(DuplicateCriterion.class);
        for (DuplicateCriterion criterion : criteria) {
            if (flag(rs, criterion.name())) {
                matchedOn.add(criterion);
            }
        }
        return new DuplicateMatch(
                rs.getString("CUSTOMER_NO"),
                rs.getString("DISPLAY_NAME"),
                rs.getString("CUSTOMER_TYPE"),
                status(rs),
                Strength.of(matchedOn),
                matchedOn);
    }
}
