package com.trendy.customer.customer.application.port.out;

import com.trendy.customer.customer.application.dto.CustomerProfile;

import java.util.List;
import java.util.Optional;

public interface CustomerProfilePort {

    Optional<CustomerProfile.RecordStatus> findStatus(String customerNo);

    Optional<CustomerProfile.KycInformation> findKyc(String customerNo);

    List<CustomerProfile.Relationship> findRelationships(String customerNo);

    Optional<CustomerProfile.PendingRequest> findPendingRequest(String customerNo);
}
