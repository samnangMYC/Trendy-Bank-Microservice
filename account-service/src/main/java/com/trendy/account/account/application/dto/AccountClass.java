package com.trendy.account.account.application.dto;

public record AccountClass(
        String classCode,
        String description,
        String classType,
        Integer dormancyDays,
        String statementType,
        String statementCycle,
        Integer statementDay,
        String limitCheckRequired,
        String overdraftFacility,
        String interestIncluded,
        String passbookFacility,
        String chequeBookFacility,
        String atmFacility,
        String status
) {}
