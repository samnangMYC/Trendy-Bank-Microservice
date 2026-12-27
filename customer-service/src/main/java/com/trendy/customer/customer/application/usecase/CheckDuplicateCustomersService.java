package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.customer.application.dto.DuplicateCheckQuery;
import com.trendy.customer.customer.application.dto.DuplicateCheckResult;
import com.trendy.customer.customer.application.exception.CustomerServicingError;
import com.trendy.customer.customer.application.exception.CustomerServicingException;
import com.trendy.customer.customer.application.port.in.CheckDuplicateCustomersUseCase;
import com.trendy.customer.customer.application.port.out.DuplicateCustomerPort;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.Locale;
import java.util.Objects;
import java.util.stream.Stream;

@Service
@RequiredArgsConstructor
public class CheckDuplicateCustomersService implements CheckDuplicateCustomersUseCase {

    private final DuplicateCustomerPort duplicateCustomerPort;

    @Override
    public DuplicateCheckResult checkDuplicates(DuplicateCheckQuery query) {

        DuplicateCheckQuery normalized = new DuplicateCheckQuery(
                name(query.name()),
                query.dateOfBirth(),
                number(query.nationalId()),
                number(query.passportNo()),
                number(query.uniqueIdValue()),
                number(query.incorporationNo()),
                phone(query.mobileNumber()),
                name(query.email()));

        // A date of birth alone says nothing.
        boolean usable = Stream.of(normalized.name(), normalized.nationalId(), normalized.passportNo(),
                        normalized.uniqueIdValue(), normalized.incorporationNo(),
                        normalized.mobileNumber(), normalized.email())
                .anyMatch(Objects::nonNull);

        if (!usable) {
            throw new CustomerServicingException(CustomerServicingError.INVALID_REQUEST,
                    "Send a name, an identification number, a mobile number or an email.");
        }
        return DuplicateCheckResult.of(duplicateCustomerPort.findDuplicates(normalized));
    }

    private static String name(String value) {
        return value == null ? null : emptyToNull(value.trim().replaceAll("\\s+", " "));
    }

    // Numbers are written with different spaces and dashes.
    private static String number(String value) {
        return value == null ? null : emptyToNull(value.replaceAll("[^\\p{L}\\p{N}]", ""));
    }

    // Local numbers are written with and without the leading zero.
    private static String phone(String value) {
        return value == null ? null : emptyToNull(value.replaceAll("[^0-9]", "").replaceFirst("^0+", ""));
    }

    private static String emptyToNull(String value) {
        return value.isEmpty() ? null : value.toUpperCase(Locale.ROOT);
    }
}
