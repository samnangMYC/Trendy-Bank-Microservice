package com.trendy.transfer.transfer.interfaces.rest;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ReversalRequest(

        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABMAKER")
        String userId,

        @NotBlank
        @Size(max = 500)
        @Schema(example = "Customer gave the wrong account")
        String reason,

        // Optional; true returns the amount but not the fee and tax
        Boolean keepCharges
) { }
