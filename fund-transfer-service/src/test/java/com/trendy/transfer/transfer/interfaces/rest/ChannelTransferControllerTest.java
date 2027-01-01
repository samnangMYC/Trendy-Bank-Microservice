package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitChannelTransferCommand;
import com.trendy.transfer.transfer.application.dto.TransferStatus;
import com.trendy.transfer.transfer.exception.TransferError;
import com.trendy.transfer.transfer.exception.TransferException;
import com.trendy.transfer.transfer.port.in.SubmitChannelTransferUseCase;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import java.math.BigDecimal;

import static org.hamcrest.Matchers.containsString;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(ChannelTransferController.class)
class ChannelTransferControllerTest {

    private static final String BODY = """
            {"channel":"%s","customerNo":"%s","sourceRef":"S1","drAccBrn":"001","drAccount":"1",
             "crAccBrn":"001","crAccount":"2","ccy":"KHR","amount":%s,"narrative":"Lunch"}""";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private SubmitChannelTransferUseCase submitUseCase;

    @ParameterizedTest
    @CsvSource({"PROCESSED, 200", "CAPTURED, 202"})
    void tellsWhetherTheTransferIsPosted(TransferStatus processStatus, int expectedStatus) throws Exception {
        when(submitUseCase.submitFromChannel(new SubmitChannelTransferCommand("MOBILE", "C1", "S1",
                "001", "1", "001", "2", "KHR", new BigDecimal("250.50"), "Lunch")))
                .thenReturn(transfer(processStatus));

        submit("MOBILE", "C1", "250.50")
                .andExpect(status().is(expectedStatus))
                .andExpect(jsonPath("$.sourceCode").value("MOBILE"))
                .andExpect(jsonPath("$.processStatus").value(processStatus.name()));
    }

    @ParameterizedTest
    @CsvSource({"'', C1, 1, channel", "MOBILE, '', 1, customerNo", "MOBILE, C1, 0, amount"})
    void rejectsInvalidRequests(String channel, String customerNo, String amount, String field) throws Exception {
        submit(channel, customerNo, amount)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value(containsString(field + ": ")));

        verifyNoInteractions(submitUseCase);
    }

    @Test
    void mapsBusinessErrors() throws Exception {
        when(submitUseCase.submitFromChannel(any()))
                .thenThrow(new TransferException(TransferError.CHANNEL_NOT_AVAILABLE, "Explanation"));

        submit("ATM", "C1", "1")
                .andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.error").value("CHANNEL_NOT_AVAILABLE"));
    }

    private ResultActions submit(
            String channel, String customerNo, String amount) throws Exception {
        return mockMvc.perform(post("/api/v1/channel-transfers").contentType(MediaType.APPLICATION_JSON)
                .content(BODY.formatted(channel, customerNo, amount)));
    }

    private static InternalTransfer transfer(TransferStatus status) {
        return TestTransfers.transfer("MOBILE", status);
    }
}
