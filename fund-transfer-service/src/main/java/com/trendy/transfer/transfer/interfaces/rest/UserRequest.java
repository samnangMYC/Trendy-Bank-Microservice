package com.trendy.transfer.transfer.interfaces.rest;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record UserRequest(

        // Must be the maker of the transfer
        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABMAKER")
        String userId
) { }
