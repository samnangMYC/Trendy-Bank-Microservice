package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.customer.application.dto.CustomerStatusAction;
import com.trendy.customer.customer.application.dto.SubmitStatusRequestCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Body of CUS-008 and CUS-009. */
@Schema(example = """
        {
          "reason": "Customer request",
          "makerId": "LABMAKER"
        }""")
public record StatusRequestBody(

        @NotBlank
        @Size(max = 500)
        String reason,

        @NotBlank
        @Size(max = 12)
        String makerId
) {
    public SubmitStatusRequestCommand toCommand(String customerNo, CustomerStatusAction action) {
        return new SubmitStatusRequestCommand(customerNo, action, reason.trim(), makerId.trim());
    }
}
