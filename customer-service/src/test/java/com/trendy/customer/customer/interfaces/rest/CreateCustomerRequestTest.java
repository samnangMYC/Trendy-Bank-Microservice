package com.trendy.customer.customer.interfaces.rest;

import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

import java.lang.reflect.RecordComponent;
import java.math.BigDecimal;
import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;

class CreateCustomerRequestTest {

    private final JsonMapper jsonMapper = JsonMapper.builder().build();
    private int next = 1;

    /** The command is built by position, so give every field its own value to detect swapped ones. */
    @Test
    void commandHasTheValueOfEveryField() {
        CreateCustomerRequest request = jsonMapper.treeToValue(
                distinctValues(CreateCustomerRequest.class), CreateCustomerRequest.class);

        JsonNode expected = jsonMapper.valueToTree(request);
        assertThat(jsonMapper.<JsonNode>valueToTree(request.toCommand())).isEqualTo(expected);
        assertThat(expected.toString()).doesNotContain("null");
    }

    @Test
    void groupsAreOptional() {
        CreateCustomerRequest request = jsonMapper.readValue(
                "{\"customerNo\":\"1\"}", CreateCustomerRequest.class);

        assertThat(request.toCommand().personal()).isNull();
        assertThat(request.toCommand().professional()).isNull();
        assertThat(request.toCommand().corporate()).isNull();
    }

    private ObjectNode distinctValues(Class<?> type) {
        ObjectNode node = jsonMapper.createObjectNode();
        for (RecordComponent component : type.getRecordComponents()) {
            int value = next++;
            if (component.getType().isRecord()) {
                node.set(component.getName(), distinctValues(component.getType()));
            } else if (component.getType() == LocalDate.class) {
                node.put(component.getName(), LocalDate.of(2000, 1, 1).plusDays(value).toString());
            } else if (component.getType() == BigDecimal.class) {
                node.put(component.getName(), value);
            } else {
                node.put(component.getName(), "value" + value);
            }
        }
        return node;
    }
}
