package com.trendy.customer.customer.application.dto;

import java.util.Set;

public record DuplicateMatch(
        String customerNo,
        String customerName,
        String customerType,
        CustomerStatus status,
        Strength strength,
        Set<DuplicateCriterion> matchedOn
) {
    /** STRONG: an official number matches. POSSIBLE: only a name or contact detail matches. */
    public enum Strength {
        STRONG,
        POSSIBLE;

        public static Strength of(Set<DuplicateCriterion> matchedOn) {
            return matchedOn.stream().anyMatch(DuplicateCriterion::isIdentifying) ? STRONG : POSSIBLE;
        }
    }
}
