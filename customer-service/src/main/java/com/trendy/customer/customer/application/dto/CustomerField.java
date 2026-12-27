package com.trendy.customer.customer.application.dto;

/**
 * Customer fields that can be updated (CUS-004). Constants are the Oracle column names
 * accepted by PKG_CUSTOMER_SERVICING; the path is the field's name in the API.
 */
public enum CustomerField {
    CUSTOMER_CATEGORY("customerCategory"),
    CUSTOMER_NAME1("customerName1"),
    CUSTOMER_NAME2("customerName2"),
    FULL_NAME("fullName"),
    SHORT_NAME("shortName"),
    SHORT_NAME2("shortName2"),
    ADDRESS_LINE1("addressLine1"),
    ADDRESS_LINE2("addressLine2"),
    ADDRESS_LINE3("addressLine3"),
    ADDRESS_LINE4("addressLine4"),
    COUNTRY("country"),
    NATIONALITY("nationality"),
    LANGUAGE("language"),
    PINCODE("pincode"),
    CUST_GROUP("custGroup"),
    UNIQUE_ID_NAME("uniqueIdName"),
    UNIQUE_ID_VALUE("uniqueIdValue"),
    FIRST_NAME("personal.firstName"),
    MIDDLE_NAME("personal.middleName"),
    LAST_NAME("personal.lastName"),
    SEX("personal.sex"),
    DATE_OF_BIRTH("personal.dateOfBirth"),
    PLACE_OF_BIRTH("personal.placeOfBirth"),
    BIRTH_COUNTRY("personal.birthCountry"),
    PASSPORT_NO("personal.passportNo"),
    PPT_ISS_DATE("personal.pptIssDate"),
    PPT_EXP_DATE("personal.pptExpDate"),
    P_NATIONAL_ID("personal.nationalId"),
    MARITAL_STATUS("personal.maritalStatus"),
    E_MAIL("personal.email"),
    MOBILE_NUMBER("personal.mobileNumber"),
    MOB_ISD_NO("personal.mobIsdNo"),
    EMPLOYER("professional.employer"),
    EMPLOYMENT_STATUS("professional.employmentStatus"),
    EMPLOYMENT_TENURE("professional.employmentTenure"),
    DESIGNATION("professional.designation"),
    PREV_EMPLOYER("professional.prevEmployer"),
    PREV_DESIGNATION("professional.prevDesignation"),
    SALARY("professional.salary"),
    SALARY_FREQ("professional.salaryFreq"),
    CCY_PERS_INCEXP("professional.ccyPersIncexp"),
    COMPANY_TYPE("corporate.companyType"),
    BUSINESS_NATURE("corporate.businessNature"),
    GROUP_NAME("corporate.groupName"),
    EMPLOYEE_NUMBER("corporate.employeeNumber"),
    ANNUAL_TURNOVER("corporate.annualTurnover"),
    PARENT_CMPNY_COUNTRY("corporate.parentCmpnyCountry"),
    OTHR_COMPANY_TYPE("corporate.othrCompanyType"),
    INCORPORATION_NO("corporate.incorporationNo"),
    INCORPORATION_DATE("corporate.incorporationDate"),
    INCORPORATION_COUNTRY("corporate.incorporationCountry"),
    REGISTERED_ADDRESS1("corporate.registeredAddress1"),
    REGISTERED_ADDRESS2("corporate.registeredAddress2"),
    REGISTERED_ADDRESS3("corporate.registeredAddress3"),
    REGISTERED_ADDRESS4("corporate.registeredAddress4");

    private final String path;

    CustomerField(String path) {
        this.path = path;
    }

    public String path() {
        return path;
    }
}
