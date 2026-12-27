package com.trendy.customer.customer.interfaces.rest;

import com.trendy.customer.customer.application.dto.DuplicateCheckQuery;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Past;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;

/** Body of CUS-006. A person's name counts only together with the date of birth. */
@Schema(example = """
        {
          "name": "Dara Sok",
          "dateOfBirth": "1990-05-17",
          "nationalId": "010203040",
          "mobileNumber": "012345678"
        }""")
public record DuplicateCheckRequest(
        @Size(max = 255) String name,
        @Past LocalDate dateOfBirth,
        @Size(max = 30) String nationalId,
        @Size(max = 30) String passportNo,
        @Size(max = 50) String uniqueIdValue,
        @Size(max = 50) String incorporationNo,
        @Size(max = 20) String mobileNumber,
        @Email @Size(max = 254) String email
) {
    public DuplicateCheckQuery toQuery() {
        return new DuplicateCheckQuery(name, dateOfBirth, nationalId, passportNo,
                uniqueIdValue, incorporationNo, mobileNumber, email);
    }
}
