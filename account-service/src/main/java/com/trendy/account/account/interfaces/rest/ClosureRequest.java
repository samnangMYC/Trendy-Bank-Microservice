package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.SubmitClosureCommand;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ClosureRequest(

        @NotBlank
        @Size(max = 500)
        @Schema(example = "Customer request")
        String reason,

        // Receives the remaining balance; optional if the balance is zero
        @Size(max = 20)
        @Schema(example = "000000000000010005")
        String offsetAccountNo,

        @Size(max = 3)
        @Schema(example = "001")
        String offsetBranchCode,

        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABMAKER")
        String makerId

) {

    public SubmitClosureCommand toCommand(String accountNo, String branchCode) {
        return new SubmitClosureCommand(
                accountNo, branchCode, reason.trim(), offsetAccountNo, offsetBranchCode, makerId.trim());
    }
}
