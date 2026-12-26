package com.trendy.customer.customer.application.port.out;

import com.trendy.customer.customer.application.dto.CustomerUpdateResult;
import com.trendy.customer.customer.application.dto.SubmitStatusRequestCommand;
import com.trendy.customer.customer.application.dto.UpdateCustomerCommand;

public interface CustomerServicingPort {

    CustomerUpdateResult updateCustomer(UpdateCustomerCommand command);

    /** @return reference of the stored request */
    String submitStatusRequest(SubmitStatusRequestCommand command);
}
