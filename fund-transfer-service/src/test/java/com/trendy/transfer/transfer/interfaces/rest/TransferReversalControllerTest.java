package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.TransferStatus;
import com.trendy.transfer.transfer.exception.TransferError;
import com.trendy.transfer.transfer.exception.TransferException;
import com.trendy.transfer.transfer.port.in.ReverseTransferUseCase;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import static com.trendy.transfer.transfer.interfaces.rest.TestTransfers.transfer;
import static org.hamcrest.Matchers.containsString;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(TransferReversalController.class)
class TransferReversalControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private ReverseTransferUseCase useCase;

    @Test
    void requestsApprovesAndRejects() throws Exception {
        when(useCase.requestReversal("FT1", "LABMAKER", "Mistake", false))
                .thenReturn(transfer("FT_INTERNAL", TransferStatus.PROCESSED));
        when(useCase.approveReversal("FT1", "LABCHECKER"))
                .thenReturn(transfer("FT_INTERNAL", TransferStatus.REVERSED));
        when(useCase.rejectReversal("FT1", "LABCHECKER", "No"))
                .thenReturn(transfer("FT_INTERNAL", TransferStatus.PROCESSED));

        send("", "{\"userId\":\"LABMAKER\",\"reason\":\" Mistake \"}")
                .andExpect(status().isOk()).andExpect(jsonPath("$.processStatus").value("PROCESSED"));
        send("/approve", "{\"checkerId\":\"LABCHECKER\"}")
                .andExpect(status().isOk()).andExpect(jsonPath("$.processStatus").value("REVERSED"));
        send("/reject", "{\"checkerId\":\"LABCHECKER\",\"remarks\":\"No\"}")
                .andExpect(status().isOk()).andExpect(jsonPath("$.processStatus").value("PROCESSED"));
    }

    @Test
    void keepsTheChargesIfAsked() throws Exception {
        when(useCase.requestReversal("FT1", "LABMAKER", "Mistake", true))
                .thenReturn(transfer("FT_INTERNAL", TransferStatus.PROCESSED));

        send("", "{\"userId\":\"LABMAKER\",\"reason\":\"Mistake\",\"keepCharges\":true}")
                .andExpect(status().isOk()).andExpect(jsonPath("$.contractRefNo").value("FT1"));
    }

    @Test
    void needsAReason() throws Exception {
        send("", "{\"userId\":\"LABMAKER\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value(containsString("reason: ")));

        verifyNoInteractions(useCase);
    }

    @ParameterizedTest
    @CsvSource({"REVERSAL_NOT_POSSIBLE, 409", "REVERSAL_WITHOUT_MONEY, 422", "MAKER_CANNOT_DECIDE, 422",
            "TRANSFER_NOT_FOUND, 404"})
    void mapsBusinessErrors(TransferError error, int expectedStatus) throws Exception {
        when(useCase.approveReversal("FT1", "LABCHECKER")).thenThrow(new TransferException(error, "Explanation"));

        send("/approve", "{\"checkerId\":\"LABCHECKER\"}")
                .andExpect(status().is(expectedStatus)).andExpect(jsonPath("$.error").value(error.name()));
    }

    private ResultActions send(String action, String body) throws Exception {
        return mockMvc.perform(post("/api/v1/internal-transfers/FT1/reversal" + action)
                .contentType(MediaType.APPLICATION_JSON).content(body));
    }
}
