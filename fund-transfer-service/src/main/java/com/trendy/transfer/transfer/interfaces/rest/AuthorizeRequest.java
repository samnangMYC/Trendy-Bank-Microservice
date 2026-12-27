package com.trendy.transfer.transfer.interfaces.rest;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record AuthorizeRequest(

        // Must differ from the maker
        @NotBlank
        @Size(max = 12)
        @Schema(example = "LABCHECKER")
        String checkerId
) { }
