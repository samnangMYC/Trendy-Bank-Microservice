package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.TransferCounts;
import com.trendy.transfer.transfer.application.dto.TransferEntry;
import com.trendy.transfer.transfer.application.dto.TransferEvent;
import com.trendy.transfer.transfer.application.dto.TransferSearch;
import com.trendy.transfer.transfer.application.dto.TransferStatus;
import com.trendy.transfer.transfer.exception.TransferError;
import com.trendy.transfer.transfer.exception.TransferException;
import com.trendy.transfer.transfer.port.in.QueryTransfersUseCase;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

import static com.trendy.transfer.transfer.interfaces.rest.TestTransfers.transfer;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(TransferQueryController.class)
class TransferQueryControllerTest {

    private static final String URL = "/api/v1/internal-transfers";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private QueryTransfersUseCase useCase;

    @Test
    void listsAQueue() throws Exception {
        when(useCase.search(new TransferSearch(TransferStatus.CAPTURED, "001", null, 2, 10)))
                .thenReturn(List.of(transfer("FT_INTERNAL", TransferStatus.CAPTURED)));

        mockMvc.perform(get(URL + "?status=CAPTURED&branch=001&page=2&size=10"))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].contractRefNo").value("FT1"));
    }

    @Test
    void listsEverythingWithoutParameters() throws Exception {
        when(useCase.search(new TransferSearch(null, null, null, 0, 50)))
                .thenReturn(List.of(transfer("MOBILE", TransferStatus.PROCESSED)));

        mockMvc.perform(get(URL)).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1));
    }

    @ParameterizedTest
    @ValueSource(strings = {"?status=NONE", "?branch=0001", "?reversalStatus=X", "?page=-1", "?size=201", "?page=a"})
    void rejectsInvalidParameters(String query) throws Exception {
        mockMvc.perform(get(URL + query))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.error").value("VALIDATION_ERROR"));

        verifyNoInteractions(useCase);
    }

    @Test
    void countsTheQueues() throws Exception {
        when(useCase.count("001")).thenReturn(new TransferCounts(Map.of(TransferStatus.CAPTURED, 3L), 2));

        mockMvc.perform(get(URL + "/counts?branch=001"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.transfers.CAPTURED").value(3))
                .andExpect(jsonPath("$.reversalsToApprove").value(2));
    }

    @Test
    void showsEventsAndEntries() throws Exception {
        LocalDate today = LocalDate.now();
        when(useCase.getEvents("FT1")).thenReturn(List.of(
                new TransferEvent(1, "SAVE", "SUCCESS", "Saved", "LABMAKER", today.atStartOfDay())));
        when(useCase.getEntries("FT1")).thenReturn(List.of(new TransferEntry(3, 1, "LIQD", "001", "1", false, "D",
                "AMT_EQUIV", "FTR", "KHR", BigDecimal.TEN, BigDecimal.TEN, today, today)));

        mockMvc.perform(get(URL + "/FT1/events"))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].eventCode").value("SAVE"));
        mockMvc.perform(get(URL + "/FT1/entries"))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].amountTag").value("AMT_EQUIV"));
    }

    @Test
    void unknownTransferHasNoEvents() throws Exception {
        when(useCase.getEvents("NONE"))
                .thenThrow(new TransferException(TransferError.TRANSFER_NOT_FOUND, "Explanation"));

        mockMvc.perform(get(URL + "/NONE/events")).andExpect(status().isNotFound());
    }
}
