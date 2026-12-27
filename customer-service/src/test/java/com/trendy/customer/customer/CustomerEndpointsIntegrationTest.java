package com.trendy.customer.customer;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;

import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.hasItem;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Runs the endpoints against the configured Oracle database, including PKG_CUSTOMER_SERVICING.
 * Every test creates its own customers and is rolled back. Needs users LABMAKER and LABCHECKER.
 */
@SpringBootTest
@AutoConfigureMockMvc
@Transactional
class CustomerEndpointsIntegrationTest {

    private static final String PERSON = "TSTPERS01";
    private static final String COMPANY = "TSTCORP01";
    private static final String STATUS_BODY = "{\"reason\":\"Customer request\",\"makerId\":\"LABMAKER\"}";

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @BeforeEach
    void createDrafts() throws Exception {
        send(post("/api/v1/customers"), """
                {"customerNo":"TSTPERS01","customerType":"I","customerCategory":"RETAIL","customerName1":"Test Person",
                 "shortName":"TSTPERSON","localBranch":"001","addressLine1":"Old street",
                 "personal":{"firstName":"Test","lastName":"Person","sex":"F","dateOfBirth":"1990-05-17",
                             "nationalId":"TST-998 877","email":"tst.person@example.com","mobileNumber":"099 555 0101"}}""")
                .andExpect(status().isCreated());
        send(post("/api/v1/customers"), """
                {"customerNo":"TSTCORP01","customerType":"C","customerCategory":"CORPORATE","customerName1":"Test Trading Co",
                 "shortName":"TSTCORP","localBranch":"001","corporate":{"incorporationNo":"TST/INC/1"}}""")
                .andExpect(status().isCreated());
    }

    // CUS-004

    @Test
    void draftIsUpdatedAtOnce() throws Exception {
        send(patch("/api/v1/customers/" + PERSON), """
                {"modNo":1,"makerId":"LABMAKER","addressLine1":"New street","addressLine2":"Unit 5",
                 "personal":{"email":null,"dateOfBirth":"1991-06-18"},
                 "professional":{"employer":"ACME","salary":1500.50,"employmentTenure":3}}""")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("APPLIED"))
                .andExpect(jsonPath("$.modNo").value(2));

        mockMvc.perform(get("/api/v1/customers/" + PERSON))
                .andExpect(jsonPath("$.addressLine1").value("New street"))
                .andExpect(jsonPath("$.addressLine2").value("Unit 5"))
                .andExpect(jsonPath("$.customerName1").value("Test Person"))
                .andExpect(jsonPath("$.personal.email").isEmpty())
                .andExpect(jsonPath("$.personal.firstName").value("Test"))
                .andExpect(jsonPath("$.personal.dateOfBirth").value("1991-06-18"))
                .andExpect(jsonPath("$.professional.employer").value("ACME"))
                .andExpect(jsonPath("$.professional.salary").value(1500.5));

        mockMvc.perform(get("/api/v1/customers/" + PERSON + "/history"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(7))
                .andExpect(jsonPath("$.content[?(@.field == 'addressLine1')].oldValue").value("Old street"))
                .andExpect(jsonPath("$.content[?(@.field == 'addressLine1')].newValue").value("New street"))
                .andExpect(jsonPath("$.content[?(@.field == 'personal.email')].oldValue")
                        .value("tst.person@example.com"));
    }

    @Test
    void updateOfAuthorizedCustomerWaitsForChecker() throws Exception {
        authorizeDraft(PERSON);

        send(patch("/api/v1/customers/" + PERSON),
                "{\"modNo\":1,\"makerId\":\"LABMAKER\",\"addressLine1\":\"New street\"}")
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.status").value("PENDING_AUTHORIZATION"))
                .andExpect(jsonPath("$.modNo").value(1));

        // Nothing changes yet, and the customer stays authorized for transfers.
        mockMvc.perform(get("/api/v1/customers/" + PERSON + "/profile"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.customer.addressLine1").value("Old street"))
                .andExpect(jsonPath("$.status.status").value("ACTIVE"))
                .andExpect(jsonPath("$.pendingRequest.action").value("UPDATE"));
        mockMvc.perform(get("/api/v1/customers/" + PERSON + "/history"))
                .andExpect(jsonPath("$.totalElements").value(0));

        send(post("/api/v1/customers/" + PERSON + "/deactivation-requests"), STATUS_BODY)
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error").value("REQUEST_ALREADY_PENDING"));

        authorizePendingRequest(PERSON);

        mockMvc.perform(get("/api/v1/customers/" + PERSON + "/profile"))
                .andExpect(jsonPath("$.customer.addressLine1").value("New street"))
                .andExpect(jsonPath("$.status.status").value("ACTIVE"))
                .andExpect(jsonPath("$.status.modNo").value(2))
                .andExpect(jsonPath("$.status.checkerId").value("LABCHECKER"))
                .andExpect(jsonPath("$.pendingRequest").isEmpty());
    }

    @Test
    void refusesInvalidUpdates() throws Exception {
        expectPatchError("{\"modNo\":9,\"makerId\":\"LABMAKER\",\"pincode\":\"1\"}", 409, "CUSTOMER_CHANGED");
        expectPatchError("{\"modNo\":1,\"makerId\":\"LABMAKER\"}", 400, "NOTHING_TO_CHANGE");
        expectPatchError("{\"modNo\":1,\"makerId\":\"LABMAKER\",\"addressLine1\":\"Old street\"}",
                400, "NOTHING_TO_CHANGE");
        expectPatchError("{\"modNo\":1,\"makerId\":\"NOBODY\",\"pincode\":\"1\"}", 422, "USER_NOT_ACTIVE");
        expectPatchError("{\"modNo\":1,\"makerId\":\"LABMAKER\",\"corporate\":{\"groupName\":\"X\"}}",
                400, "INVALID_REQUEST");

        send(patch("/api/v1/customers/" + PERSON), """
                {"modNo":1,"makerId":"LABMAKER","customerName1":null,"personal":{"sex":"X","email":"nope"}}""")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value(containsString("customerName1")))
                .andExpect(jsonPath("$.message").value(containsString("personal.sex")))
                .andExpect(jsonPath("$.message").value(containsString("personal.email")));

        send(patch("/api/v1/customers/NOPE"), "{\"modNo\":1,\"makerId\":\"LABMAKER\",\"pincode\":\"1\"}")
                .andExpect(status().isNotFound());
    }

    // CUS-005

    @Test
    void profileOfDraft() throws Exception {
        mockMvc.perform(get("/api/v1/customers/" + COMPANY + "/profile"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.customer.corporate.incorporationNo").value("TST/INC/1"))
                .andExpect(jsonPath("$.status.status").value("DRAFT"))
                .andExpect(jsonPath("$.status.modNo").value(1))
                .andExpect(jsonPath("$.relationships").isEmpty());

        mockMvc.perform(get("/api/v1/customers/NOPE/profile")).andExpect(status().isNotFound());
        mockMvc.perform(get("/api/v1/customers/NOPE/history"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error").value("CUSTOMER_NOT_FOUND"));
    }

    // CUS-006

    @Test
    void findsDuplicates() throws Exception {
        send(post("/api/v1/customers/duplicate-checks"), """
                {"name":"person  test","dateOfBirth":"1990-05-17","nationalId":"tst998877","mobileNumber":"995550101"}""")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.duplicateFound").value(true))
                .andExpect(jsonPath("$.matches[0].customerNo").value(PERSON))
                .andExpect(jsonPath("$.matches[0].strength").value("STRONG"))
                .andExpect(jsonPath("$.matches[0].matchedOn", hasItem("NATIONAL_ID")))
                .andExpect(jsonPath("$.matches[0].matchedOn", hasItem("NAME_AND_DATE_OF_BIRTH")))
                .andExpect(jsonPath("$.matches[0].matchedOn", hasItem("MOBILE_NUMBER")));

        send(post("/api/v1/customers/duplicate-checks"), "{\"name\":\"TEST TRADING CO\"}")
                .andExpect(jsonPath("$.matches[0].customerNo").value(COMPANY))
                .andExpect(jsonPath("$.matches[0].strength").value("POSSIBLE"));

        send(post("/api/v1/customers/duplicate-checks"), "{\"incorporationNo\":\"TST INC 1\",\"email\":\"a@b.example\"}")
                .andExpect(jsonPath("$.matches.length()").value(1))
                .andExpect(jsonPath("$.matches[0].customerNo").value(COMPANY));

        send(post("/api/v1/customers/duplicate-checks"), "{\"nationalId\":\"TST-NOT-THERE\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.duplicateFound").value(false));

        send(post("/api/v1/customers/duplicate-checks"), "{\"dateOfBirth\":\"1990-05-17\"}")
                .andExpect(status().isBadRequest());
    }

    // CUS-008 and CUS-009

    @Test
    void deactivatesAndReactivatesAfterAuthorization() throws Exception {
        String url = "/api/v1/customers/" + COMPANY;

        send(post(url + "/deactivation-requests"), STATUS_BODY)
                .andExpect(status().is(422))
                .andExpect(jsonPath("$.error").value("CUSTOMER_NOT_AUTHORIZED"));

        authorizeDraft(COMPANY);
        send(post(url + "/reactivation-requests"), STATUS_BODY)
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error").value("CUSTOMER_ALREADY_ACTIVE"));

        send(post(url + "/deactivation-requests"), STATUS_BODY)
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.action").value("DEACTIVATE"))
                .andExpect(jsonPath("$.requestStatus").value("PENDING_AUTHORIZATION"));
        authorizePendingRequest(COMPANY);

        mockMvc.perform(get(url + "/profile")).andExpect(jsonPath("$.status.status").value("INACTIVE"));
        send(patch(url), "{\"modNo\":2,\"makerId\":\"LABMAKER\",\"pincode\":\"1\"}")
                .andExpect(status().is(422))
                .andExpect(jsonPath("$.error").value("CUSTOMER_INACTIVE"));

        send(post(url + "/reactivation-requests"), STATUS_BODY).andExpect(status().isAccepted());
        authorizePendingRequest(COMPANY);

        mockMvc.perform(get(url + "/profile")).andExpect(jsonPath("$.status.status").value("ACTIVE"));
        mockMvc.perform(get(url + "/history").param("size", "1"))
                .andExpect(jsonPath("$.totalElements").value(2))
                .andExpect(jsonPath("$.totalPages").value(2))
                .andExpect(jsonPath("$.content[0].action").value("REACTIVATE"))
                .andExpect(jsonPath("$.content[0].oldValue").value("INACTIVE"))
                .andExpect(jsonPath("$.content[0].newValue").value("ACTIVE"));
    }

    @Test
    void customerWithOpenAccountCannotBeDeactivated() throws Exception {
        String customerNo = jdbcTemplate.queryForObject("""
                SELECT MIN(A.CUST_NO)
                  FROM STTM_CUST_ACCOUNT A
                  JOIN STTM_CUSTOMER C ON C.CUSTOMER_NO = A.CUST_NO
                 WHERE A.RECORD_STAT = 'O' AND C.RECORD_STAT = 'O' AND C.AUTH_STAT = 'A'
                   AND NOT EXISTS (SELECT 1 FROM VW_CUSTOMER_PENDING_REQUEST P WHERE P.CUSTOMER_NO = A.CUST_NO)
                """, String.class);

        send(post("/api/v1/customers/" + customerNo + "/deactivation-requests"), STATUS_BODY)
                .andExpect(status().is(422))
                .andExpect(jsonPath("$.error").value("OPEN_ACCOUNTS_EXIST"));
    }

    // CUS-001 and CUS-002

    @Test
    void searchesWithEveryFilter() throws Exception {
        mockMvc.perform(get("/api/v1/customers").param("search", "tstpers").param("customerType", "i")
                        .param("customerCategory", "retail").param("localBranch", "001"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(1))
                .andExpect(jsonPath("$.totalPages").value(1))
                .andExpect(jsonPath("$.content[0].customerNo").value(PERSON));

        mockMvc.perform(get("/api/v1/customers").param("search", "tstpers").param("customerType", "C"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isEmpty());

        // Past the last page
        mockMvc.perform(get("/api/v1/customers").param("search", "tstpers").param("page", "5"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(1))
                .andExpect(jsonPath("$.content").isEmpty());
    }

    @Test
    void invalidInputIsNotAServerError() throws Exception {
        mockMvc.perform(get("/api/v1/customers").param("size", "101"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value(containsString("size")));

        send(post("/api/v1/customers"),
                "{\"customerNo\":\"TSTX\",\"customerType\":\"I\",\"customerName1\":\"X\",\"localBranch\":\"001\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Customer category is required."));
    }

    @Test
    void servesSwagger() throws Exception {
        mockMvc.perform(get("/swagger-ui.html")).andExpect(status().is3xxRedirection());
        mockMvc.perform(get("/swagger-ui/index.html")).andExpect(status().isOk());
        mockMvc.perform(get("/v3/api-docs"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.paths['/api/v1/customers/{customerId}'].patch").exists())
                .andExpect(jsonPath("$.components.schemas.UpdateCustomerRequest.properties.addressLine1").exists())
                .andExpect(jsonPath("$.components.schemas.Personal.properties.email").exists())
                .andExpect(jsonPath("$.components.schemas.UpdateCustomerRequest.required",
                        containsInAnyOrder("modNo", "makerId")));
    }

    @Test
    void unknownUrlAndMethodAreClientErrors() throws Exception {
        mockMvc.perform(get("/nothing-here")).andExpect(status().isNotFound());
        mockMvc.perform(patch("/api/v1/customers")).andExpect(status().isMethodNotAllowed());
    }

    private void expectPatchError(String body, int expectedStatus, String error) throws Exception {
        send(patch("/api/v1/customers/" + PERSON), body)
                .andExpect(status().is(expectedStatus))
                .andExpect(jsonPath("$.error").value(error));
    }

    private ResultActions send(
            MockHttpServletRequestBuilder request, String body)
            throws Exception {
        return mockMvc.perform(request.contentType(MediaType.APPLICATION_JSON).content(body));
    }

    private void authorizeDraft(String customerNo) {
        jdbcTemplate.update("""
                UPDATE STTM_CUSTOMER
                   SET AUTH_STAT = 'A', ONCE_AUTH = 'Y', CHECKER_ID = 'LABCHECKER', CHECKER_DT_STAMP = SYSDATE
                 WHERE CUSTOMER_NO = ?""", customerNo);
    }

    private void authorizePendingRequest(String customerNo) {
        String refNo = jdbcTemplate.queryForObject(
                "SELECT REQUEST_REF_NO FROM VW_CUSTOMER_PENDING_REQUEST WHERE CUSTOMER_NO = ?",
                String.class, customerNo);
        jdbcTemplate.update("{call PKG_CUSTOMER_SERVICING.AUTHORIZE_REQUEST(?, ?)}", refNo, "LABCHECKER");
    }
}
