#include "../Helpers/WatchdogTiming.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    const uint64_t second = 1000000000ULL;
    for (uint64_t i = 0; i < 10000; ++i) {
        const uint64_t jitter = (i * 7919) % 50000000;
        const uint64_t sleep = (2 + i * 37) * second;
        enum phase state = MONITORING;
        for (int pass = 0; pass < 2; ++pass) {
            const uint64_t timeout = (pass ? 5 : 30) * second;
            const uint64_t awake = timeout + jitter;
            assert(next_phase(state, true, awake, awake) == MONITORING);
            assert(next_phase(state, false, awake + sleep, awake) == MONITORING);
            assert(next_phase(state, false, timeout, timeout - 1) == MONITORING);
            assert(next_phase(state, false, awake + 6 * second, awake + 6 * second) == MONITORING);
            state = next_phase(state, false, awake, awake);
            assert(state == (pass ? UNRESPONSIVE : CONFIRMING));
        }
    }
    puts("Passed 10,000 watchdog timing cases with heartbeats, sleep, delayed scheduling and hangs");
}
