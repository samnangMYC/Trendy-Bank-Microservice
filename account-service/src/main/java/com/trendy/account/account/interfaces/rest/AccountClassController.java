package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountClass;
import com.trendy.account.account.application.dto.AccountClassDetails;
import com.trendy.account.account.port.in.GetAccountClassUseCase;
import com.trendy.account.account.port.in.ListAccountClassesUseCase;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Locale;

@Tag(name = "Account classes")
@RestController
@RequestMapping("/api/v1/account-classes")
@RequiredArgsConstructor
public class AccountClassController {

    private final ListAccountClassesUseCase listAccountClassesUseCase;
    private final GetAccountClassUseCase getAccountClassUseCase;

    @Operation(summary = "ACC-008 List account classes")
    @ApiResponse(responseCode = "200", description = "All account classes", useReturnTypeSchema = true)
    @GetMapping
    public ResponseEntity<List<AccountClass>> listAccountClasses() {
        return ResponseEntity.ok(listAccountClassesUseCase.listAccountClasses());
    }

    @Operation(
            summary = "ACC-009 Get an account class",
            description = "Includes the limits per currency.")
    @ApiResponse(responseCode = "200", description = "Account class", useReturnTypeSchema = true)
    @ApiResponse(responseCode = "400", description = "Invalid request")
    @ApiResponse(responseCode = "404", description = "Account class not found")
    @GetMapping("/{classCode}")
    public ResponseEntity<AccountClassDetails> getAccountClass(
            @PathVariable @Size(max = 6) String classCode) {

        return ResponseEntity.ok(
                getAccountClassUseCase.getAccountClass(classCode.toUpperCase(Locale.ROOT)));
    }
}
