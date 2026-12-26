package com.trendy.customer.customer.application.dto;

/** What two customers can have in common (CUS-006). */
public enum DuplicateCriterion {
    NATIONAL_ID(true),
    PASSPORT_NO(true),
    UNIQUE_ID(true),
    INCORPORATION_NO(true),
    NAME_AND_DATE_OF_BIRTH(false),
    COMPANY_NAME(false),
    MOBILE_NUMBER(false),
    EMAIL(false);

    private final boolean identifying;

    DuplicateCriterion(boolean identifying) {
        this.identifying = identifying;
    }

    /** True for official numbers, which should belong to one customer only. */
    public boolean isIdentifying() {
        return identifying;
    }
}
