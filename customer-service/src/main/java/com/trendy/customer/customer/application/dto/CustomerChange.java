package com.trendy.customer.customer.application.dto;

import java.time.LocalDateTime;

/**
 * One changed field (CUS-007).
 *
 * @param modNo version created by the change; fields changed together share it
 * @param checkerId null if a draft was changed, which needs no authorization
 */
public record CustomerChange(
        int modNo,
        String action,
        String field,
        String oldValue,
        String newValue,
        String requestRefNo,
        String makerId,
        String checkerId,
        LocalDateTime changedAt
) { }
