package com.trendy.account.account.interfaces.rest;

import com.trendy.account.account.application.dto.AccountClass;
import com.trendy.account.account.application.dto.AccountClassCurrency;
import com.trendy.account.account.application.dto.AccountClassDetails;
import com.trendy.account.account.application.dto.AccountServiceRequest;
import com.trendy.account.account.application.dto.AccountStatusAction;
import com.trendy.account.account.application.dto.SubmitClosureCommand;
import com.trendy.account.account.application.dto.SubmitStatusActionCommand;
import com.trendy.account.account.exception.AccountClassNotFoundException;
import com.trendy.account.account.exception.AccountServicingError;
import com.trendy.account.account.exception.AccountServicingException;
import com.trendy.account.account.port.in.GetAccountClassUseCase;
import com.trendy.account.account.port.in.ListAccountClassesUseCase;
import com.trendy.account.account.port.in.SubmitAccountClosureUseCase;
import com.trendy.account.account.port.in.SubmitStatusActionUseCase;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.math.BigDecimal;
import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest({AccountServicingController.class, AccountClassController.class})
class AccountServicingControllerTest {

    private static final AccountClass SAVINGS = new AccountClass("CIRD01", "Instant", "S", 180,
            "S", "M", 1, "Y", "N", "Y", "N", "N", "N", "ACTIVE");

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private SubmitStatusActionUseCase statusActionUseCase;

    @MockitoBean
    private SubmitAccountClosureUseCase closureUseCase;

    @MockitoBean
    private ListAccountClassesUseCase listUseCase;

    @MockitoBean
    private GetAccountClassUseCase classUseCase;

    @Test
    void statusActionIsAcceptedForAuthorization() throws Exception {
        when(statusActionUseCase.submitStatusAction(new SubmitStatusActionCommand(
                "1", "001", AccountStatusAction.FREEZE, "Court order", "LABMAKER")))
                .thenReturn(AccountServiceRequest.pending("ASR1", "1", "001", "FREEZE"));

        mockMvc.perform(post("/api/v1/accounts/1/status-actions").param("branchCode", "001")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"action":"FREEZE","reason":" Court order ","makerId":"LABMAKER"}"""))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.requestRefNo").value("ASR1"))
                .andExpect(jsonPath("$.requestStatus").value("PENDING_AUTHORIZATION"));
    }

    @Test
    void closureIsAcceptedForAuthorization() throws Exception {
        when(closureUseCase.submitClosure(new SubmitClosureCommand(
                "1", null, "Moving", "2", null, "LABMAKER")))
                .thenReturn(AccountServiceRequest.pending("ASR2", "1", "001", "CLOSE"));

        mockMvc.perform(post("/api/v1/accounts/1/closure")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"reason":"Moving","offsetAccountNo":"2","makerId":"LABMAKER"}"""))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.action").value("CLOSE"));
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "{\"action\":\"EXPLODE\",\"reason\":\"x\",\"makerId\":\"M\"}",
            "{\"reason\":\"x\",\"makerId\":\"M\"}",
            "{\"action\":\"BLOCK\",\"reason\":\" \",\"makerId\":\"M\"}",
            "{\"action\":\"BLOCK\",\"reason\":\"x\",\"makerId\":\"MORE-THAN-12-CHARS\"}"
    })
    void rejectsInvalidStatusActions(String body) throws Exception {
        mockMvc.perform(post("/api/v1/accounts/1/status-actions")
                        .contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isBadRequest());

        verifyNoInteractions(statusActionUseCase);
    }

    @ParameterizedTest
    @CsvSource({
            "ACCOUNT_NOT_FOUND, 404", "REQUEST_ALREADY_PENDING, 409", "STATUS_ALREADY_SET, 409",
            "INVALID_OFFSET_ACCOUNT, 422", "USER_NOT_ACTIVE, 422", "UNSUPPORTED_ACTION, 400"
    })
    void mapsBusinessErrors(AccountServicingError error, int expectedStatus) throws Exception {
        when(closureUseCase.submitClosure(any()))
                .thenThrow(new AccountServicingException(error, "Explanation"));

        mockMvc.perform(post("/api/v1/accounts/1/closure")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"x\",\"makerId\":\"M\"}"))
                .andExpect(status().is(expectedStatus))
                .andExpect(jsonPath("$.error").value(error.name()))
                .andExpect(jsonPath("$.message").value("Explanation"));
    }

    @Test
    void listsAccountClasses() throws Exception {
        when(listUseCase.listAccountClasses()).thenReturn(List.of(SAVINGS));

        mockMvc.perform(get("/api/v1/account-classes"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].classCode").value("CIRD01"));
    }

    @Test
    void returnsAccountClassWithCurrencies() throws Exception {
        when(classUseCase.getAccountClass("CIRD01")).thenReturn(new AccountClassDetails(
                SAVINGS, List.of(new AccountClassCurrency("KHR", BigDecimal.ONE, null, null, null, null))));

        mockMvc.perform(get("/api/v1/account-classes/cird01"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.classCode").value("CIRD01"))
                .andExpect(jsonPath("$.currencies[0].minBalance").value(1));
    }

    @Test
    void unknownAccountClassIs404() throws Exception {
        when(classUseCase.getAccountClass("NONE")).thenThrow(new AccountClassNotFoundException());

        mockMvc.perform(get("/api/v1/account-classes/NONE"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error").value("ACCOUNT_CLASS_NOT_FOUND"));
    }
}
