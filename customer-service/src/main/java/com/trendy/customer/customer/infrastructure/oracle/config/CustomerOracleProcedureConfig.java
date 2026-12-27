package com.trendy.customer.customer.infrastructure.oracle.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.simple.SimpleJdbcCall;

@Configuration
public class CustomerOracleProcedureConfig {

    @Bean("createCustomerProcedure")
    public SimpleJdbcCall createCustomerProcedure(
            JdbcTemplate jdbcTemplate,
            @Value("${app.oracle.package-schema:}") String packageSchema
    ) {
        SimpleJdbcCall call = new SimpleJdbcCall(jdbcTemplate)
                .withCatalogName("PKG_CUSTOMER_MAINTENANCE")
                .withProcedureName("CREATE_CUSTOMER");

        if (packageSchema != null && !packageSchema.isBlank()) {
            call.withSchemaName(packageSchema.trim());
        }

        // Parameter metadata is read from Oracle's package specification.
        // Keep metadata enabled so Oracle %TYPE parameters and nullable inputs
        // are bound using the actual database parameter types.
        return call;
    }
}
