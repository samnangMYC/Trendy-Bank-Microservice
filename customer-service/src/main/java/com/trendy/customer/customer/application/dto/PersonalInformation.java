package com.trendy.customer.customer.application.dto;

import java.time.LocalDate;

public record PersonalInformation(
        String firstName,
        String middleName,
        String lastName,
        String sex,
        LocalDate dateOfBirth,
        String placeOfBirth,
        String birthCountry,
        String passportNo,
        LocalDate pptIssDate,
        LocalDate pptExpDate,
        String nationalId,
        String maritalStatus,
        String email,
        String mobileNumber,
        String mobIsdNo
) {
}
