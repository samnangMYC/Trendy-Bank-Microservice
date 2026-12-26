package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.common.api.ApiError;
import com.trendy.customer.customer.application.exception.CustomerServicingException;
import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.validation.FieldError;
import org.springframework.web.ErrorResponse;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.HandlerMethodValidationException;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

import java.time.Instant;
import java.util.UUID;
import java.util.stream.Collectors;

@RestControllerAdvice
public class CustomerExceptionHandler {
    private static final Logger log = LoggerFactory.getLogger(CustomerExceptionHandler.class);

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ApiError> handleValidation(
            MethodArgumentNotValidException ex,
            HttpServletRequest request
    ) {
        String message = ex.getBindingResult().getFieldErrors().stream()
                .map(this::formatFieldError)
                .distinct()
                .collect(Collectors.joining("; "));
        return response(HttpStatus.BAD_REQUEST, message, request, null);
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ApiError> handleInvalidJson(
            HttpMessageNotReadableException ex,
            HttpServletRequest request
    ) {
        return response(HttpStatus.BAD_REQUEST, "Request body is missing or contains invalid JSON.", request, null);
    }

    @ExceptionHandler(DataIntegrityViolationException.class)
    public ResponseEntity<ApiError> handleDataConflict(
            DataIntegrityViolationException ex,
            HttpServletRequest request
    ) {
        String traceId = UUID.randomUUID().toString();
        log.warn("Customer registration constraint conflict. traceId={}", traceId, ex);
        return response(HttpStatus.CONFLICT,
                "Customer registration conflicts with an existing database record.", request, traceId);
    }

    @ExceptionHandler(DataAccessException.class)
    public ResponseEntity<ApiError> handleDatabaseError(
            DataAccessException ex,
            HttpServletRequest request
    ) {
        String traceId = UUID.randomUUID().toString();
        log.error("Oracle customer operation failed. traceId={}", traceId, ex);
        return response(HttpStatus.INTERNAL_SERVER_ERROR,
                "The customer operation could not be completed. Contact support with the trace ID.",
                request, traceId);
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiError> handleUnexpected(
            Exception ex,
            HttpServletRequest request
    ) {
        // Spring's own client errors, such as an unknown URL (404) or a wrong method (405)
        if (ex instanceof ErrorResponse error && error.getStatusCode().is4xxClientError()) {
            HttpStatus status = HttpStatus.valueOf(error.getStatusCode().value());
            return response(status, status.getReasonPhrase() + ".", request, null);
        }

        String traceId = UUID.randomUUID().toString();
        log.error("Unexpected customer service error. traceId={}", traceId, ex);
        return response(HttpStatus.INTERNAL_SERVER_ERROR,
                "An unexpected error occurred. Contact support with the trace ID.", request, traceId);
    }

    @ExceptionHandler(CustomerServicingException.class)
    public ResponseEntity<ApiError> handleServicingError(
            CustomerServicingException ex,
            HttpServletRequest request
    ) {
        // No default: a new error must be given a status here.
        HttpStatus status = switch (ex.getError()) {
            case INVALID_REQUEST, NOTHING_TO_CHANGE -> HttpStatus.BAD_REQUEST;
            case CUSTOMER_NOT_FOUND -> HttpStatus.NOT_FOUND;
            case REQUEST_ALREADY_PENDING, CUSTOMER_CHANGED, CUSTOMER_ALREADY_ACTIVE -> HttpStatus.CONFLICT;
            case CUSTOMER_INACTIVE, CUSTOMER_NOT_AUTHORIZED, OPEN_ACCOUNTS_EXIST, USER_NOT_ACTIVE,
                 CUSTOMER_DECEASED -> HttpStatus.UNPROCESSABLE_CONTENT;
        };
        return response(status, ex.getError().name(), ex.getMessage(), request, null);
    }

    // Used instead of MethodArgumentNotValidException when path or query parameters have constraints too.
    @ExceptionHandler(HandlerMethodValidationException.class)
    public ResponseEntity<ApiError> handleParameterValidation(
            HandlerMethodValidationException ex,
            HttpServletRequest request
    ) {
        String message = ex.getParameterValidationResults().stream()
                .flatMap(result -> result.getResolvableErrors().stream()
                        .map(error -> error instanceof FieldError fieldError
                                ? formatFieldError(fieldError)
                                : result.getMethodParameter().getParameterName()
                                        + ": " + error.getDefaultMessage()))
                .distinct()
                .collect(Collectors.joining("; "));
        return response(HttpStatus.BAD_REQUEST, message, request, null);
    }

    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ApiError> handleTypeMismatch(
            MethodArgumentTypeMismatchException ex,
            HttpServletRequest request
    ) {
        return response(HttpStatus.BAD_REQUEST, ex.getName() + ": Invalid value", request, null);
    }

    private String formatFieldError(FieldError error) {
        return error.getField() + ": " + error.getDefaultMessage();
    }

    private ResponseEntity<ApiError> response(
            HttpStatus status,
            String message,
            HttpServletRequest request,
            String traceId
    ) {
        return response(status, status.getReasonPhrase(), message, request, traceId);
    }

    private ResponseEntity<ApiError> response(
            HttpStatus status,
            String error,
            String message,
            HttpServletRequest request,
            String traceId
    ) {
        ApiError body = new ApiError(
                Instant.now(),
                status.value(),
                error,
                message,
                request.getRequestURI(),
                traceId
        );
        return ResponseEntity.status(status).body(body);
    }
}
