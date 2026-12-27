package com.trendy.customer.customer.infrastructure.oracle.adapter;

import com.trendy.customer.common.pagination.PageResult;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Component;

import java.util.List;

/** Reads one page of a query together with the total number of rows. */
@Component
@RequiredArgsConstructor
class OraclePageReader {

    private final NamedParameterJdbcTemplate jdbcTemplate;

    /**
     * @param columns select list
     * @param source  FROM clause including any WHERE; it is also used for counting
     * @param orderBy must be unique per row, otherwise pages can overlap
     */
    <T> PageResult<T> read(String columns, String source, String orderBy,
                           MapSqlParameterSource params, int page, int size, RowMapper<T> mapper) {

        Long count = jdbcTemplate.queryForObject("SELECT COUNT(*) " + source, params, Long.class);
        long total = count == null ? 0 : count;
        long offset = (long) page * size;

        if (offset >= total) {
            return PageResult.of(List.of(), page, size, total);
        }

        params.addValue("offset", offset).addValue("size", size);
        List<T> content = jdbcTemplate.query(
                "SELECT " + columns + " " + source + " ORDER BY " + orderBy
                        + " OFFSET :offset ROWS FETCH NEXT :size ROWS ONLY",
                params, mapper);

        return PageResult.of(content, page, size, total);
    }
}
