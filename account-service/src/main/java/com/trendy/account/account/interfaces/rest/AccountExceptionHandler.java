package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.exception.AccountClassNotFoundException;
import com.trendy.account.account.exception.AccountNotFoundException;
import com.trendy.account.account.exception.AccountServicingException;
import com.trendy.account.account.exception.AmbiguousAccountException;
import com.trendy.account.account.exception.CoreBankingBusinessException;
import com.trendy.account.account.exception.CoreBankingIntegrationException;
import com.trendy.account.account.exception.CustomerNotFoundException;
import com.trendy.account.common.ApiError;
import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.HandlerMethodValidationException;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.stream.Collectors;


@RestControllerAdvice(basePackageClasses = AccountController.class)
public class AccountExceptionHandler {

    private static final Logger log =
            LoggerFactory.getLogger(AccountExceptionHandler.class);

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ApiError> handleValidation(
            MethodArgumentNotValidException ex,
            HttpServletRequest request) {

        String message = ex.getBindingResult().getFieldErrors().stream()
                .map(AccountExceptionHandler::formatFieldError)
                .distinct()
                .collect(Collectors.joining("; "));

        return buildError(
                HttpStatus.BAD_REQUEST,
                "VALIDATION_ERROR",
                message,
                request
        );
    }

    // Constraints declared directly on path variables and request parameters.
    @ExceptionHandler(HandlerMethodValidationException.class)
    public ResponseEntity<ApiError> handleParameterValidation(
            HandlerMethodValidationException ex,
            HttpServletRequest request) {

        String message = ex.getParameterValidationResults().stream()
                .flatMap(result -> result.getResolvableErrors().stream()
                        .map(error -> result.getMethodParameter().getParameterName()
                                + ": " + error.getDefaultMessage()))
                .distinct()
                .collect(Collectors.joining("; "));

        return buildError(
                HttpStatus.BAD_REQUEST,
                "VALIDATION_ERROR",
                message,
                request
        );
    }

    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ApiError> handleTypeMismatch(
            MethodArgumentTypeMismatchException ex,
            HttpServletRequest request) {

        return buildError(
                HttpStatus.BAD_REQUEST,
                "VALIDATION_ERROR",
                ex.getName() + ": Invalid value",
                request
        );
    }

    @ExceptionHandler(AccountNotFoundException.class)
    public ResponseEntity<ApiError> handleAccountNotFound(
            AccountNotFoundException ex,
            HttpServletRequest request) {

        return buildError(
                HttpStatus.NOT_FOUND,
                "ACCOUNT_NOT_FOUND",
                ex.getMessage(),
                request
        );
    }

    @ExceptionHandler(AccountClassNotFoundException.class)
    public ResponseEntity<ApiError> handleAccountClassNotFound(
            AccountClassNotFoundException ex,
            HttpServletRequest request) {

        return buildError(
                HttpStatus.NOT_FOUND,
                "ACCOUNT_CLASS_NOT_FOUND",
                ex.getMessage(),
                request
        );
    }

    @ExceptionHandler(AccountServicingException.class)
    public ResponseEntity<ApiError> handleServicingError(
            AccountServicingException ex,
            HttpServletRequest request) {

        HttpStatus status = switch (ex.getError()) {
            case INVALID_REQUEST, UNSUPPORTED_ACTION -> HttpStatus.BAD_REQUEST;
            case ACCOUNT_NOT_FOUND -> HttpStatus.NOT_FOUND;
            case STATUS_ALREADY_SET, REQUEST_ALREADY_PENDING -> HttpStatus.CONFLICT;
            default -> HttpStatus.UNPROCESSABLE_ENTITY;
        };

        return buildError(status, ex.getError().name(), ex.getMessage(), request);
    }

    @ExceptionHandler(CustomerNotFoundException.class)
    public ResponseEntity<ApiError> handleCustomerNotFound(
            CustomerNotFoundException ex,
            HttpServletRequest request) {

        return buildError(
                HttpStatus.NOT_FOUND,
                "CUSTOMER_NOT_FOUND",
                ex.getMessage(),
                request
        );
    }

    @ExceptionHandler(AmbiguousAccountException.class)
    public ResponseEntity<ApiError> handleAmbiguousAccount(
            AmbiguousAccountException ex,
            HttpServletRequest request) {

        return buildError(
                HttpStatus.CONFLICT,
                "BRANCH_CODE_REQUIRED",
                ex.getMessage(),
                request
        );
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ApiError> handleUnreadableBody(
            HttpMessageNotReadableException ex,
            HttpServletRequest request) {

        return buildError(
                HttpStatus.BAD_REQUEST,
                "INVALID_REQUEST_BODY",
                "Request body is missing or contains invalid JSON.",
                request
        );
    }

    @ExceptionHandler(CoreBankingBusinessException.class)
    public ResponseEntity<ApiError> handleBusinessError(
            CoreBankingBusinessException ex,
            HttpServletRequest request) {

        log.warn("FLEXCUBE rejected account-opening request. Code: {}",
                ex.getErrorCode());

        return buildError(
                HttpStatus.UNPROCESSABLE_ENTITY,
                "BUSINESS_RULE_VIOLATION",
                "Account opening was rejected by core banking validation.",
                request
        );
    }

    @ExceptionHandler(CoreBankingIntegrationException.class)
    public ResponseEntity<ApiError> handleIntegrationError(
            CoreBankingIntegrationException ex,
            HttpServletRequest request) {

        log.error("Core banking integration failure", ex);

        return buildError(
                HttpStatus.BAD_GATEWAY,
                "CORE_BANKING_ERROR",
                "Unable to complete the core banking operation.",
                request
        );
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiError> handleUnexpectedError(
            Exception ex,
            HttpServletRequest request) {

        log.error("Unexpected Account Service error", ex);

        return buildError(
                HttpStatus.INTERNAL_SERVER_ERROR,
                "INTERNAL_SERVER_ERROR",
                "An unexpected error occurred.",
                request
        );
    }

    // Type conversion messages expose Java class names, so replace them.
    private static String formatFieldError(FieldError error) {
        return error.getField() + ": "
                + (error.isBindingFailure() ? "Invalid value" : error.getDefaultMessage());
    }

    private ResponseEntity<ApiError> buildError(
            HttpStatus status,
            String error,
            String message,
            HttpServletRequest request) {

        ApiError response = new ApiError(
                OffsetDateTime.now(ZoneId.of("Asia/Phnom_Penh")),
                status.value(),
                error,
                message,
                request.getRequestURI(),
                request.getRequestId()
        );

        return ResponseEntity.status(status).body(response);
    }
}