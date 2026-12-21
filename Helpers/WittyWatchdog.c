// The signed-in app owns the write end of an anonymous pipe. This process
// accepts no PID or executable arguments and can only signal its own parent.
#include <errno.h>
#include <libproc.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include "WatchdogTiming.h"
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

static bool is_witty(pid_t parent) {
    char helper[PROC_PIDPATHINFO_MAXSIZE], app[PROC_PIDPATHINFO_MAXSIZE];
    const char suffix[] = "/Contents/Helpers/WittyWatchdog";
    if (parent <= 1 || getppid() != parent ||
        proc_pidpath(getpid(), helper, sizeof(helper)) <= 0 ||
        proc_pidpath(parent, app, sizeof(app)) <= 0) return false;

    size_t n = strlen(helper);
    if (n <= strlen(suffix)) return false;
    n -= strlen(suffix);
    return strcmp(helper + n, suffix) == 0 && strncmp(app, helper, n) == 0 &&
           strcmp(app + n, "/Contents/MacOS/Witty") == 0;
}

int main(void) {
    const pid_t parent = getppid();
    struct stat input;
    if (!is_witty(parent) || fstat(STDIN_FILENO, &input) || !S_ISFIFO(input.st_mode)) return 1;

    enum phase state = MONITORING;
    struct pollfd pipe = { .fd = STDIN_FILENO, .events = POLLIN };
    for (;;) {
        const int timeout = timeout_ms(state);
        uint64_t start = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
        uint64_t awake = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        int result = poll(&pipe, 1, timeout);
        if (result < 0 && errno == EINTR) continue;
        if (result < 0) return 1;
        if (result > 0) {
            if (pipe.revents & (POLLHUP | POLLERR | POLLNVAL)) return 0;
            char bytes[256];
            ssize_t count = read(STDIN_FILENO, bytes, sizeof(bytes));
            if (count < 0 && errno == EINTR) continue;
            if (count <= 0) return 0;
        }
        uint64_t elapsed = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - start;
        uint64_t running = clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - awake;
        state = next_phase(state, result > 0, elapsed, running);
        if (state != UNRESPONSIVE) continue;
        // Recheck both identity and pipe immediately before asking launchd to recover.
        if (!is_witty(parent) || poll(&pipe, 1, 0) != 0 || getppid() != parent) return 0;
        return kill(parent, SIGKILL) == 0 ? 0 : 1;
    }
}
