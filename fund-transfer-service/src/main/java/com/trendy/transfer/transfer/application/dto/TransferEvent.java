package com.trendy.transfer.transfer.application.dto;

import java.time.LocalDateTime;

/** One step in the life of a transfer, such as SAVE, AUTH or LIQD. */
public record TransferEvent(
        int seqNo,
        String eventCode,
        String status,
        String description,
        String userId,
        LocalDateTime eventDate
) { }
