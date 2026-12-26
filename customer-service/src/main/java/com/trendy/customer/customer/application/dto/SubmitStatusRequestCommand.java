package com.trendy.customer.customer.application.dto;

public record SubmitStatusRequestCommand(
        String customerNo,
        CustomerStatusAction action,
        String reason,
        String makerId
) { }
