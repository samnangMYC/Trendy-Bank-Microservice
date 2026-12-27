package com.trendy.account.account.application.dto;

import com.fasterxml.jackson.annotation.JsonUnwrapped;

import java.util.List;

/**
 * @param currencies limits per currency; empty if none are set up for the class
 */
public record AccountClassDetails(
        @JsonUnwrapped AccountClass accountClass,
        List<AccountClassCurrency> currencies
) {}
