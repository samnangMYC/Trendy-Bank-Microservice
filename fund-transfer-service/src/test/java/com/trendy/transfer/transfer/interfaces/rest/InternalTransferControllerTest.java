package com.trendy.transfer.transfer.interfaces.rest;

import com.trendy.transfer.transfer.application.dto.AmendTransferCommand;
import com.trendy.transfer.transfer.application.dto.AuthorizeTransferCommand;
import com.trendy.transfer.transfer.application.dto.InternalTransfer;
import com.trendy.transfer.transfer.application.dto.SubmitTransferCommand;
import com.trendy.transfer.transfer.application.dto.TransferStatus;
import com.trendy.transfer.transfer.exception.CoreBankingIntegrationException;
import com.trendy.transfer.transfer.exception.TransferError;
import com.trendy.transfer.transfer.exception.TransferException;
import com.trendy.transfer.transfer.port.in.AuthorizeTransferUseCase;
import com.trendy.transfer.transfer.port.in.ChangeTransferUseCase;
import com.trendy.transfer.transfer.port.in.GetTransferUseCase;
import com.trendy.transfer.transfer.port.in.RejectTransferUseCase;
import com.trendy.transfer.transfer.port.in.SubmitTransferUseCase;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.math.BigDecimal;

import static org.hamcrest.Matchers.containsString;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(InternalTransferController.class)
class InternalTransferControllerTest {

    private static final String URL = "/api/v1/internal-transfers";

    private static final String BODY = """
            {"sourceRef":"%s","drAccBrn":"001","drAccount":"1","crAccBrn":"001","crAccount":"2",
             "ccy":"%s","amount":%s,"narrative":"Rent","makerId":"LABMAKER"}""";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private SubmitTransferUseCase submitUseCase;

    @MockitoBean
    private GetTransferUseCase getUseCase;

    @MockitoBean
    private AuthorizeTransferUseCase authorizeUseCase;

    @MockitoBean
    private RejectTransferUseCase rejectUseCase;

    @MockitoBean
    private ChangeTransferUseCase changeUseCase;

    @Test
    void submitIsAcceptedForAuthorization() throws Exception {
        when(submitUseCase.submit(new SubmitTransferCommand("S1", "001", "1", "001", "2", "KHR",
                new BigDecimal("250.50"), null, "Rent", "LABMAKER", false, false)))
                .thenReturn(transfer(TransferStatus.CAPTURED));

        mockMvc.perform(post(URL).contentType(MediaType.APPLICATION_JSON)
                        .content(BODY.formatted("S1", "KHR", "250.50")))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.contractRefNo").value("FT1"))
                .andExpect(jsonPath("$.chargeAmount").value(1.10))
                .andExpect(jsonPath("$.processStatus").value("CAPTURED"));
    }

    @ParameterizedTest
    @CsvSource({
            "'', KHR, 1, sourceRef",
            "MORE-THAN-16-CHARS, KHR, 1, sourceRef",
            "S1, khr, 1, ccy",
            "S1, KHR, 0, amount",
            "S1, KHR, -5, amount",
            "S1, KHR, 1.001, amount",
            "S1, KHR, null, amount"
    })
    void rejectsInvalidRequests(String sourceRef, String ccy, String amount, String field) throws Exception {
        mockMvc.perform(post(URL).contentType(MediaType.APPLICATION_JSON)
                        .content(BODY.formatted(sourceRef, ccy, amount)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.message").value(containsString(field + ": ")));

        verifyNoInteractions(submitUseCase);
    }

    @Test
    void rejectsUnreadableBody() throws Exception {
        mockMvc.perform(post(URL).contentType(MediaType.APPLICATION_JSON).content("{"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error").value("INVALID_REQUEST_BODY"));
    }

    @ParameterizedTest
    @CsvSource({
            "INVALID_REQUEST, 400", "ACCOUNT_NOT_FOUND, 404", "DUPLICATE_SOURCE_REF, 409",
            "ACCOUNT_BUSY, 409", "INSUFFICIENT_BALANCE, 422", "CURRENCY_MISMATCH, 422", "USER_NOT_ACTIVE, 422",
            "CONFIRMATION_REQUIRED, 409", "USER_LIMIT_EXCEEDED, 422", "BRANCH_CLOSED, 422"
    })
    void mapsBusinessErrors(TransferError error, int expectedStatus) throws Exception {
        when(submitUseCase.submit(any())).thenThrow(new TransferException(error, "Explanation"));

        mockMvc.perform(post(URL).contentType(MediaType.APPLICATION_JSON)
                        .content(BODY.formatted("S1", "KHR", "1")))
                .andExpect(status().is(expectedStatus))
                .andExpect(jsonPath("$.error").value(error.name()))
                .andExpect(jsonPath("$.message").value("Explanation"));
    }

    @Test
    void hidesCoreBankingDetails() throws Exception {
        when(getUseCase.getTransfer("FT1"))
                .thenThrow(new CoreBankingIntegrationException("ORA-00942: secret table"));

        mockMvc.perform(get(URL + "/FT1"))
                .andExpect(status().isBadGateway())
                .andExpect(jsonPath("$.message").value("Unable to complete the core banking operation."));
    }

    @Test
    void authorizes() throws Exception {
        when(authorizeUseCase.authorize(new AuthorizeTransferCommand("FT1", "LABCHECKER", false, null, null, null, null)))
                .thenReturn(transfer(TransferStatus.PROCESSED));

        mockMvc.perform(post(URL + "/FT1/authorize").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"checkerId\":\"LABCHECKER\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.processStatus").value("PROCESSED"));
    }

    @Test
    void authorizesWithTypedFieldsAndConfirmedWarnings() throws Exception {
        when(authorizeUseCase.authorize(new AuthorizeTransferCommand(
                "FT1", "LABCHECKER", true, new BigDecimal("250.50"), null, null, "2")))
                .thenReturn(transfer(TransferStatus.PROCESSED));

        mockMvc.perform(post(URL + "/FT1/authorize").contentType(MediaType.APPLICATION_JSON).content("""
                        {"checkerId":"LABCHECKER","acceptOverrides":true,"amount":250.50,"crAccount":"2"}"""))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.processStatus").value("PROCESSED"));
    }

    @Test
    void savesAnUnfinishedTransferOnHold() throws Exception {
        when(submitUseCase.submit(new SubmitTransferCommand("S1", null, null, null, null, null,
                null, null, null, "LABMAKER", false, true)))
                .thenReturn(transfer(TransferStatus.HOLD));

        mockMvc.perform(post(URL + "/hold").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"sourceRef\":\"S1\",\"makerId\":\"LABMAKER\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.processStatus").value("HOLD"));
    }

    @Test
    void amends() throws Exception {
        when(changeUseCase.amend(new AmendTransferCommand("FT1", "001", "1", "001", "2", "KHR",
                new BigDecimal("5"), null, null, "LABMAKER", true)))
                .thenReturn(transfer(TransferStatus.CAPTURED));

        mockMvc.perform(put(URL + "/FT1").contentType(MediaType.APPLICATION_JSON).content("""
                        {"drAccBrn":"001","drAccount":"1","crAccBrn":"001","crAccount":"2","ccy":"KHR","amount":5,
                         "userId":"LABMAKER","acceptOverrides":true}"""))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.processStatus").value("CAPTURED"));
    }

    @Test
    void amendNeedsAllFields() throws Exception {
        mockMvc.perform(put(URL + "/FT1").contentType(MediaType.APPLICATION_JSON).content("{\"userId\":\"LABMAKER\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value(containsString("crAccount: ")));

        verifyNoInteractions(changeUseCase);
    }

    @Test
    void deletes() throws Exception {
        when(changeUseCase.delete("FT1", "LABMAKER")).thenReturn(transfer(TransferStatus.CANCELLED));

        mockMvc.perform(post(URL + "/FT1/delete").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":\"LABMAKER\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.processStatus").value("CANCELLED"));
    }

    @Test
    void rejectsTransfer() throws Exception {
        when(rejectUseCase.reject("FT1", "LABCHECKER", "Wrong account"))
                .thenReturn(transfer(TransferStatus.REJECTED));

        mockMvc.perform(post(URL + "/FT1/reject").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"checkerId\":\"LABCHECKER\",\"remarks\":\" Wrong account \"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.processStatus").value("REJECTED"));
    }

    @Test
    void rejectNeedsRemarks() throws Exception {
        mockMvc.perform(post(URL + "/FT1/reject").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"checkerId\":\"LABCHECKER\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value(containsString("remarks: ")));

        verifyNoInteractions(rejectUseCase);
    }

    private static InternalTransfer transfer(TransferStatus status) {
        return TestTransfers.transfer("FT_INTERNAL", status);
    }
}
