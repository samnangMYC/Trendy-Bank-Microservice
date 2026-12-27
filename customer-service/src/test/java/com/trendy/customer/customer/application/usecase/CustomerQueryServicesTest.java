package com.trendy.customer.customer.application.usecase;

import com.trendy.customer.common.pagination.PageResult;
import com.trendy.customer.customer.application.dto.CustomerChange;
import com.trendy.customer.customer.application.dto.SearchCustomersQuery;
import com.trendy.customer.customer.application.exception.CustomerNotFoundException;
import com.trendy.customer.customer.application.exception.CustomerServicingError;
import com.trendy.customer.customer.application.exception.CustomerServicingException;
import com.trendy.customer.customer.application.port.out.CustomerHistoryPort;
import com.trendy.customer.customer.application.port.out.CustomerQueryPort;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatExceptionOfType;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class CustomerQueryServicesTest {

    private final CustomerQueryPort queryPort = mock(CustomerQueryPort.class);
    private final CustomerHistoryPort historyPort = mock(CustomerHistoryPort.class);

    @Test
    void historyTellsAnUnchangedCustomerFromAnUnknownOne() {
        PageResult<CustomerChange> empty = PageResult.of(List.of(), 0, 20, 0);
        when(historyPort.findHistory("KNOWN", 0, 20)).thenReturn(empty);
        when(historyPort.findHistory("UNKNOWN", 0, 20)).thenReturn(empty);
        when(queryPort.existsByCustomerNo("KNOWN")).thenReturn(true);
        var service = new GetCustomerHistoryService(queryPort, historyPort);

        assertThat(service.getCustomerHistory("KNOWN", 0, 20)).isEqualTo(empty);
        assertThatExceptionOfType(CustomerNotFoundException.class)
                .isThrownBy(() -> service.getCustomerHistory("UNKNOWN", 0, 20));
    }

    @Test
    void searchNormalizesFilters() {
        new SearchCustomersService(queryPort)
                .search(new SearchCustomersQuery(" Dara ", " i ", "  ", null, 0, 20));

        verify(queryPort).search(new SearchCustomersQuery("Dara", "I", null, null, 0, 20));
    }

    @Test
    void blankCustomerIdIsAnInvalidRequest() {
        assertThatExceptionOfType(CustomerServicingException.class)
                .isThrownBy(() -> new GetCustomerDetailsService(queryPort).getCustomerDetails(" "))
                .extracting(CustomerServicingException::getError)
                .isEqualTo(CustomerServicingError.INVALID_REQUEST);
    }

    @Test
    void pageCountIsRoundedUp() {
        assertThat(PageResult.of(List.of(), 0, 20, 0).totalPages()).isZero();
        assertThat(PageResult.of(List.of(), 0, 20, 20).totalPages()).isEqualTo(1);
        assertThat(PageResult.of(List.of(), 0, 20, 21).totalPages()).isEqualTo(2);
    }
}
