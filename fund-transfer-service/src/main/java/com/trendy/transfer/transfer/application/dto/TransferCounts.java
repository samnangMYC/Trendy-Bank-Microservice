package com.trendy.transfer.transfer.application.dto;

import java.util.Map;

/** How many transfers each queue has. A status without transfers is missing. */
public record TransferCounts(
        Map<TransferStatus, Long> transfers,
        long reversalsToApprove
) { }
