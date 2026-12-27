package com.trendy.customer.common.pagination;

import java.util.List;

/** One page of a larger result. */
public record PageResult<T>(
        List<T> content,
        int page,
        int size,
        long totalElements,
        int totalPages
) {
    public static <T> PageResult<T> of(List<T> content, int page, int size, long totalElements) {
        return new PageResult<>(content, page, size, totalElements, (int) Math.ceilDiv(totalElements, size));
    }
}
