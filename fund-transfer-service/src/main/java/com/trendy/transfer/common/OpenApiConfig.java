package com.trendy.transfer.common;

import io.swagger.v3.core.converter.ModelConverters;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.Operation;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.media.Content;
import io.swagger.v3.oas.models.media.MediaType;
import io.swagger.v3.oas.models.media.Schema;
import io.swagger.v3.oas.models.responses.ApiResponse;
import org.springdoc.core.customizers.OpenApiCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * API documentation: Swagger UI at /swagger-ui.html, OpenAPI JSON at /v3/api-docs.
 */
@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI fundTransferServiceOpenApi() {
        return new OpenAPI().info(new Info()
                .title("Trendy Bank - Fund Transfer Service")
                .description("Internal transfers from branches and channels: entry, amendment, authorization, reversal and queues.")
                .version("v1"));
    }

    // Controllers declare only their own error codes; the shared codes and body are added here.
    @Bean
    public OpenApiCustomizer errorResponses() {
        return openApi -> {
            ModelConverters.getInstance(true).readAll(ApiError.class)
                    .forEach(openApi.getComponents()::addSchemas);

            openApi.getPaths().values().stream()
                    .flatMap(path -> path.readOperations().stream())
                    .forEach(OpenApiConfig::describeErrors);
        };
    }

    private static void describeErrors(Operation operation) {
        operation.getResponses()
                .addApiResponse("500", new ApiResponse().description("Unexpected error"))
                .addApiResponse("502", new ApiResponse().description("Core banking is unavailable or failed"));

        operation.getResponses().forEach((status, response) -> {
            if (!status.startsWith("2")) {
                response.setContent(new Content().addMediaType("application/json",
                        new MediaType().schema(new Schema<>().$ref("#/components/schemas/ApiError"))));
            }
        });
    }
}
