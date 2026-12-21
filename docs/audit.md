# Witty reliability checks

## 1.10.0 resource measurements

Witty now builds the menu when it opens and releases it on close. With the menu, editor and preview closed on an unlocked Mac, it skips local system readings. Opening a surface refreshes the relevant readings. Configured live feeds keep their refresh schedules. Unchanged widget files reuse their validated contents. Closing the editor releases its wallpaper thumbnail.

| Workload | Metric | 1.9.1 | 1.10.0 |
| --- | --- | ---: | ---: |
| Unlocked, idle app and watchdog | CPU, share of one core | 0.0705% | 0.0173% |
| | Mean physical footprint | 29.03 MiB | 14.46 MiB |
| | Process energy over 126 seconds | 182.35 mJ | 30.08 mJ |
| Ten visible panels including WebKit | CPU, share of one core | 45.7% | 11.3% |
| | Mean physical footprint | 253.09 MiB | 244.79 MiB |
| | Process energy over approximately 8 seconds | 3.42 J | 1.42 J |

Both versions ran on the same Apple silicon Mac with macOS 27.3. Samples used `proc_pid_rusage` with `RUSAGE_INFO_V6`, CPU time divided by elapsed time, mean physical footprint sampled once per second and the change in `ri_energy_nj`. Energy counters vary with scheduling and exclude costs such as the display and WindowServer. They cannot predict battery life.

- **Idle.** Two signed release builds ran side by side with isolated preferences, Miso and nine built-in widgets, no API requests and two minute-based refreshes. The watchdog alone used 0.0006% CPU in both runs and about 1 MiB. Its three-second heartbeat and recovery timeouts are unchanged.
- **Visible.** Run `./test.sh --profile` from an unlocked desktop. The optimized test build shows six offline web starters and four native panels. Sample from `ready` for eight seconds after the three-second warmup. Include the host, six new WebContent processes and the new WebKit GPU and networking processes. The table averages two runs per version in old, new, new, old order. All six content processes exited within four seconds of dismissal. WebKit still held about 19 MiB in the GPU process at that point.
- **Motion and interaction.** Run `./test.sh` on the supported display size to check Miso's moving frames, simulated display sleep and wake, clicks and the unlock fade. Run `./Scripts/check-web.zsh` after building to exercise the starter designs. These checks use previews. They do not measure dropped frames on the real lock screen.

## 1.9.1 hang recovery

The installed login job starts a signed helper before AppKit launches. A timer in the main run loop's common modes writes a byte to a private pipe every three seconds. Writes are nonblocking. If the helper exits, the next pulse starts a replacement. Normal shutdown closes the pipe.

After 30 seconds of silence and five more seconds of confirmation, the helper checks its parent and pipe again. It can only stop the parent Witty executable in its own bundle. The existing login job then restarts Witty under the same rapid-failure limit. The installer checks both processes before discarding its backup.

- `./test.sh --model` includes 10,000 simulated timing cases covering early timers, sleep, scheduling delays, recovery during confirmation and sustained missed heartbeats.
- `./Scripts/check-watchdog.zsh` uses production timeouts in a disposable AppKit job. It suspends the process, blocks the main thread, stops the helper, pauses for 31 seconds and checks clean exit. Only the test job receives signals.
- Local release verification uses a temporary bundle identifier and isolated preferences. The real Mac stays unlocked.

This detects a stalled main run loop while macOS, the helper and the login agent can still run. A stalled background operation can leave the main loop responsive. A system-wide freeze or suspension of both processes can delay recovery. Sleep is tested through clock simulations. Standalone builds and widget CLI commands run without supervision.

## 1.9.0 audit

| Pass | What changed | How to reproduce |
| --- | --- | --- |
| Startup and shutdown | The installed login job restarts on failure with a 15-second launch throttle. A fourth launch within two minutes without a normal quit pauses widgets and offers Resume Widgets. | Run `./Scripts/check-restart.zsh` for a forced stop and clean exit of a temporary job. Run `./test.sh --model` for the launch history, clock changes and clean quit. |
| Session and display | A missing session dictionary during wake preserves the previous lock state. Retry a failed panel attachment once during a confirmed lock. A later lock, wake or preview can try again. Interrupted fades have a cleanup deadline. Closing the editor releases its previews. | Run `./test.sh` for the menu, simulated lock events, retry and fade. Run `./test.sh --offscreen` for 100 interrupted exits on two display geometries. |
| Layout and files | Reject saved layouts over 64 KiB before decoding. Bound drag deltas before converting to integers. Serialize competing CLI installs across the capacity check and rename. | Run `./test.sh --stress` for 10,000 actions, 200 persistence checks, 100 drag boundaries, 4,000 mutated inputs, a locked directory, the 64-file limit and a named pipe. |
| Data and rendering | Cancel provider work when its last pin disappears, use a monotonic refresh clock and coalesce wallpaper reads. Reload a lost renderer twice within a minute using the latest state. Ignore stale callbacks and past taps. | The stress suite reorders 10,000 overlapping batches. Offscreen checks exercise 2,000 poller cancellations, 40 fresh readings and WebKit termination callbacks in a hidden window. Run `./Scripts/check-web.zsh` after a release build to verify starter widgets and targeted clicks. |

Local stress and offscreen checks also passed with Xcode AddressSanitizer. Leak detection was disabled. The older Command Line Tools sanitizer stalled inside its own initialization before the tests began.

### Coverage limits

The restart probe uses the installer's launch configuration and a disposable process. The renderer test injects WebKit's termination callback and waits for the replacement page to receive state. Tests leave the Mac unlocked. They do not reproduce physical display removal, power loss, a real locked session, every macOS release or every possible third-party script. Version 1.9.0 handled exits only. Version 1.9.1 adds the watchdog described above. During live checks GitHub and weather responded, Docker and Ollama were offline, Tailscale was stopped and WARP was off.

# Witty 1.4 audit and verification

## Interface review

The native menu and editor have a clear primary action. The preview dominates the window and the sidebar keeps global controls separate from widget-specific settings. The remaining visual risk is contrast against user-selected images, especially under transparent styles.

## Findings

Three passes identified **three high, four medium and two low** priority findings. The first eight have code changes and regression checks or visual review. The last remains a design trade-off.

| Priority | Area | Impact and response | Verification |
| --- | --- | --- | --- |
| High | Saved state · Layout.swift | An extreme stacked width could trap during collision checks. Validate all dimensions before reading any neighbor geometry. | Recovery tests with extreme integers, overlapping pins and duplicate IDs |
| High | Recovery · Layout.swift | Damaged data could restore default widgets against the user's choice. Preserve the original and start empty. | Invalid JSON and valid empty-layout checks |
| High | Installation · Scripts/session.zsh | Process-name matching alone could stop another app. Check bundle and agent identity and restrict termination to the installed executable path. | Script validation, migration and running-agent checks |
| Medium | Data · Services.swift | Late replies could restore hidden or replaced readings. Track request identity independently for each widget. | Mixed GitHub batches, hide and re-enable, weather replacement |
| Medium | Availability · Services.swift | An open output pipe could stall refresh. Bound command time and output, cap HTTP responses and reject implausible temperatures. | Failure, timeout, oversize and malformed provider fixtures |
| Medium | Interaction · main.swift, Interaction.swift | A disabled or removed panel could retain pressed or flipped state. Clear touch state and detach retired views. | Preview interrupted by simulated lock, repeated unlock, hide and show, disabled clicks |
| Medium | Input · Layout.swift | Long pasted text could multiply across undo entries. Limit memos to 140 characters and titles to 60 with additional byte bounds. | Emoji, combining marks, Arabic, Japanese and 100 quick toggles |
| Low | Accessibility · Canvas.swift | A pointer-only editing gesture lacked an equivalent accessibility action. Add named actions and adjustable sizing, and hide the decorative wallpaper. | Compile and editor interaction checks. A full VoiceOver walkthrough remains outstanding. |
| Low | Theme · Widget.swift | Bare and Minimal rely on the wallpaper for contrast. Use Ink or Paper on busy backgrounds. | Inspect theme previews against the actual wallpaper before relying on either transparent style. |

## Release checks

- Run the model suite and compile the optimized app with warnings treated as errors. GitHub Actions covers these checks without installing an agent.
- Run the offscreen suite and review the 950 × 580 and 1230 × 740 renders. The compact sidebar scrolls. The toolbar stays visible.
- Run the native interaction suite on a 1512 × 982 display. It uses temporary preferences and exercises the actual panel windows, then calls the session handlers directly. It never requests a system lock.
- Check the live providers separately. During local review GitHub and weather responded. Tailscale was stopped, WARP was off, and Docker and Ollama were offline. Running-service results for those tools need another pass when available.
- Verify the installed app signature, single running agent, and migrated layout. Keep machine preferences, bookmarks and wallpaper captures out of version control.

A real locked session, every macOS version and display combination, and every assistive technology were outside the automated checks. Repeat the preview and an authorized real-session test after OS changes because the private SkyLight interface may change.
