package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountStatusAction;
import com.trendy.account.account.application.dto.SubmitStatusActionCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record StatusActionRequest(

        @NotNull
        AccountStatusAction action,

        @NotBlank
        @Size(max = 500)
        @Schema(example = "Customer request")
        String reason,

        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABMAKER")
        String makerId

) {

    public SubmitStatusActionCommand toCommand(String accountNo, String branchCode) {
        return new SubmitStatusActionCommand(
                accountNo, branchCode, action, reason.trim(), makerId.trim());
    }
}
