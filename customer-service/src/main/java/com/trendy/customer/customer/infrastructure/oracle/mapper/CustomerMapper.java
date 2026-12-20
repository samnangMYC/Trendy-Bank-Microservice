//package com.trendy.customer.customer.infrastructure.oracle.mapper;
//
//import com.trendy.customer.customer.application.dto.*;
//import com.trendy.customer.customer.infrastructure.oracle.dto.CustomerSearchRow;
//import org.mapstruct.Mapper;
//import org.mapstruct.Mapping;
//
//@Mapper(componentModel = "spring")
//public interface CustomerMapper {
//
//    @Mapping(target = "personal", expression = "java(personal(row))")
//    @Mapping(target = "professional", expression = "java(professional(row))")
//    @Mapping(target = "corporate", expression = "java(corporate(row))")
//    CustomerSummary toSummary(CustomerSearchRow row);
//
//    default PersonalInformation personal(CustomerSearchRow r) {
//        if (r.getPCustomerNo() == null) return null;
//
//        return new PersonalInformation(
//                r.getPFirstName(), r.getPMiddleName(), r.getPLastName(),
//                r.getPSex(), r.getPDateOfBirth(), r.getPPlaceOfBirth(),
//                r.getPBirthCountry(), r.getPPassportNo(),
//                r.getPPptIssDate(), r.getPPptExpDate(),
//                r.getPNationalId(), r.getPMaritalStatus(),
//                r.getPEMail(), r.getPMobileNumber(), r.getPMobIsdNo()
//        );
//    }
//
//    default ProfessionalInformation professional(CustomerSearchRow r) {
//        if (r.getPrCustomerNo() == null) return null;
//
//        return new ProfessionalInformation(
//                r.getPrEmployer(), r.getPrEmploymentStatus(),
//                r.getPrEmploymentTenure(), r.getPrDesignation(),
//                r.getPrPrevEmployer(), r.getPrPrevDesignation(),
//                r.getPrSalary(), r.getPrSalaryFreq(), r.getPrCcyPersIncExp()
//        );
//    }
//
//    default CorporateInformation corporate(CustomerSearchRow r) {
//        if (r.getCoCustomerNo() == null) return null;
//
//        return new CorporateInformation(
//                r.getCoCompanyType(), r.getCoBusinessNature(),
//                r.getCoGroupName(), r.getCoEmployeeNumber(),
//                r.getCoAnnualTurnover(), r.getCoParentCmpnyCountry(),
//                r.getCoOthrCompanyType(), r.getCoIncorporationNo(),
//                r.getCoIncorporationDate(), r.getCoIncorporationCountry(),
//                r.getCoRegisteredAddress1(), r.getCoRegisteredAddress2(),
//                r.getCoRegisteredAddress3(), r.getCoRegisteredAddress4(),
//                r.getCoKycComments(), r.getCoKycNxtReviewDate()
//        );
//    }
//}