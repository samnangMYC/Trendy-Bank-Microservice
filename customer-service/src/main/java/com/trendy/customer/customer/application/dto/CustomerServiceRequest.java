package com.trendy.customer.customer.application.dto;

/** A stored request. The customer changes only after another user authorizes it. */
public record CustomerServiceRequest(
        String requestRefNo,
        String customerNo,
        CustomerStatusAction action,
        String requestStatus
) {
    public static CustomerServiceRequest pending(
            String requestRefNo, String customerNo, CustomerStatusAction action) {
        return new CustomerServiceRequest(requestRefNo, customerNo, action, "PENDING_AUTHORIZATION");
    }
}
