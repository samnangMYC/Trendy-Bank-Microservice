package com.trendy.customer.customer.application.dto;

/** Effective customer status, derived from the record, authorization and restriction flags. */
public enum CustomerStatus {
    INACTIVE,
    DECEASED,
    FROZEN,
    DRAFT,
    ACTIVE;

    public static CustomerStatus of(
            String recordStat, String authStat, boolean frozen, boolean deceased) {

        if ("C".equals(recordStat)) return INACTIVE;
        if (deceased) return DECEASED;
        if (frozen) return FROZEN;
        return "U".equals(authStat) ? DRAFT : ACTIVE;
    }
}
