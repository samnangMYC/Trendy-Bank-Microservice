package com.trendy.customer.customer.application.dto;

import java.util.List;

public record DuplicateCheckResult(
        boolean duplicateFound,
        List<DuplicateMatch> matches
) {
    public static DuplicateCheckResult of(List<DuplicateMatch> matches) {
        return new DuplicateCheckResult(!matches.isEmpty(), matches);
    }
}
