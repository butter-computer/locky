#pragma once

#include <stdbool.h>
#include <stdint.h>

enum phase { MONITORING, CONFIRMING, UNRESPONSIVE };

static inline int timeout_ms(enum phase state) {
    return state == CONFIRMING ? 5000 : 30000;
}

static inline enum phase next_phase(enum phase state, bool heartbeat,
                                    uint64_t elapsed_ns, uint64_t awake_ns) {
    // A heartbeat always wins, including one during the final confirmation.
    // Restart the observation window if the machine slept, the timer fired
    // early, or the helper itself lost a significant amount of scheduling time.
    const uint64_t timeout = timeout_ms(state) * 1000000ULL;
    if (heartbeat || awake_ns < timeout || elapsed_ns > awake_ns + 1000000000ULL ||
        elapsed_ns > timeout + 5000000000ULL) return MONITORING;
    return state == CONFIRMING ? UNRESPONSIVE : CONFIRMING;
}
