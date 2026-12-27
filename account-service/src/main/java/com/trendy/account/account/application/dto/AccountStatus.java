package com.trendy.account.account.application.dto;

/**
 * Effective account status, derived by VW_ACCOUNT_SEARCH from the record, authorization
 * and restriction flags. Constants must match the view's ACCOUNT_STATUS values.
 */
public enum AccountStatus {
    CLOSED,
    PENDING_AUTHORIZATION,
    FROZEN,
    BLOCKED,
    DORMANT,
    ACTIVE
}
