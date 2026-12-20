# Locky 1.4 audit and verification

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
