package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.common.ApiError;
import com.trendy.transfer.transfer.exception.CoreBankingIntegrationException;
import com.trendy.transfer.transfer.exception.TransferException;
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

@RestControllerAdvice(basePackageClasses = InternalTransferController.class)
public class TransferExceptionHandler {

    private static final Logger log = LoggerFactory.getLogger(TransferExceptionHandler.class);

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ApiError> handleValidation(
            MethodArgumentNotValidException ex, HttpServletRequest request) {

        String message = ex.getBindingResult().getFieldErrors().stream()
                .map(error -> error.getField() + ": " + error.getDefaultMessage())
                .distinct()
                .collect(Collectors.joining("; "));

        return buildError(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", message, request);
    }

    // Raised by methods with constraints on path variables; it then covers body fields too.
    @ExceptionHandler(HandlerMethodValidationException.class)
    public ResponseEntity<ApiError> handleParameterValidation(
            HandlerMethodValidationException ex, HttpServletRequest request) {

        String message = ex.getParameterValidationResults().stream()
                .flatMap(result -> result.getResolvableErrors().stream()
                        .map(error -> (error instanceof FieldError field
                                ? field.getField()
                                : result.getMethodParameter().getParameterName())
                                + ": " + error.getDefaultMessage()))
                .distinct()
                .collect(Collectors.joining("; "));

        return buildError(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", message, request);
    }

    // A query parameter of the wrong type, such as an unknown status.
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ApiError> handleParameterType(
            MethodArgumentTypeMismatchException ex, HttpServletRequest request) {

        return buildError(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", ex.getName() + ": is not valid", request);
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ApiError> handleUnreadableBody(
            HttpMessageNotReadableException ex, HttpServletRequest request) {

        return buildError(HttpStatus.BAD_REQUEST, "INVALID_REQUEST_BODY",
                "Request body is missing or contains invalid JSON.", request);
    }

    @ExceptionHandler(TransferException.class)
    public ResponseEntity<ApiError> handleTransferError(
            TransferException ex, HttpServletRequest request) {

        HttpStatus status = switch (ex.getError()) {
            case INVALID_REQUEST -> HttpStatus.BAD_REQUEST;
            case TRANSFER_NOT_FOUND, ACCOUNT_NOT_FOUND -> HttpStatus.NOT_FOUND;
            case DUPLICATE_SOURCE_REF, NOT_AWAITING_AUTHORIZATION, ACCOUNT_BUSY, CONFIRMATION_REQUIRED,
                 NOT_CHANGEABLE, REVERSAL_NOT_POSSIBLE -> HttpStatus.CONFLICT;
            default -> HttpStatus.UNPROCESSABLE_ENTITY;
        };

        return buildError(status, ex.getError().name(), ex.getMessage(), request);
    }

    @ExceptionHandler(CoreBankingIntegrationException.class)
    public ResponseEntity<ApiError> handleIntegrationError(
            CoreBankingIntegrationException ex, HttpServletRequest request) {

        log.error("Core banking integration failure", ex);

        return buildError(HttpStatus.BAD_GATEWAY, "CORE_BANKING_ERROR",
                "Unable to complete the core banking operation.", request);
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiError> handleUnexpectedError(Exception ex, HttpServletRequest request) {

        log.error("Unexpected Fund Transfer Service error", ex);

        return buildError(HttpStatus.INTERNAL_SERVER_ERROR, "INTERNAL_SERVER_ERROR",
                "An unexpected error occurred.", request);
    }

    private static ResponseEntity<ApiError> buildError(
            HttpStatus status, String error, String message, HttpServletRequest request) {

        return ResponseEntity.status(status).body(new ApiError(
                OffsetDateTime.now(ZoneId.of("Asia/Phnom_Penh")),
                status.value(),
                error,
                message,
                request.getRequestURI(),
                request.getRequestId()
        ));
    }
}
