package com.trendy.account.account.application.dto;

/**
 * Status changes supported by PKG_ACCOUNT_SERVICING.SUBMIT_STATUS_CHANGE.
 */
public enum AccountStatusAction {
    BLOCK,
    UNBLOCK,
    FREEZE,
    UNFREEZE,
    NO_DEBIT,
    ALLOW_DEBIT,
    NO_CREDIT,
    ALLOW_CREDIT,
    REACTIVATE
}
