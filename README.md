<img src="docs/images/locky.png" width="104" alt="Wink Stack, the Locky icon">

# Locky

[![macOS checks](https://github.com/butter-computer/locky/actions/workflows/macos.yml/badge.svg)](https://github.com/butter-computer/locky/actions/workflows/macos.yml)

Locky puts interactive widgets on the lock screen of a signed-in Mac. Pick from 34 built-in widgets in the menu bar, drag them into place over your wallpaper, and try their click actions without locking your Mac.

![Locky layout editor showing five widgets beside the theme and accent controls](docs/images/layout.png)

> [!IMPORTANT]
> Anyone at the locked Mac can read visible widgets. With clicks enabled, they can also reveal details or start and stop the focus timer. Keep sensitive information out of memos, countdown names and other public text.

## Install from source

Use a Mac running macOS 14 or later with Apple's Command Line Tools installed. Run `xcode-select --install` if needed. The deployment target is macOS 14. Lock screen support depends on private macOS APIs and can change between OS releases.

```sh
git clone https://github.com/butter-computer/locky.git
cd locky
./install.sh
```

The installer builds and ad hoc signs Locky for your Mac, runs the tests, installs `~/Applications/Locky.app` and registers a per-user login agent. Run it as your usual user. Tests may briefly show the editor and preview widgets. They leave the Mac unlocked.

Upgrading from **LockWidgets** automatically imports your layout and preferences on first launch. The installer archives the previous app and agent under `.build/legacy.*` after Locky starts. The old preferences remain available.

## Create widgets with an agent

Click **Agent** beside **Edit Layout** to copy a prompt. Paste it into a coding agent on your Mac and describe a widget, for example “Show the time in Paris with a gold clock and the date on click.” The agent can use the installed app to validate and install a JSON file. Pin it from **View All → Custom**.

Read the [custom widget guide](docs/custom-widgets.md) or open **… → Custom Widget Guide** from the menu bar. Try the [reading goal](Examples/reading-goal.json), [Paris clock](Examples/paris-clock.json) and [countdown](Examples/launch-day.json) examples. Widgets use native Locky controls and never run code. Text and progress are snapshots. Clocks and countdowns update automatically.

## First layout

<img align="right" width="255" alt="Locky menu with pinned widgets and visibility switches" src="docs/images/menu.png">

1. Click the winking stack icon in the menu bar. Open **View All**, search by name or category, then click **+** to pin a widget.
2. Return to **Pinned**. A switch hides a widget and reserves its place. Click the name to inspect it. You can keep up to ten pins, including hidden ones.
3. Choose **Edit Layout**. Drag a widget to move it and use its lower-right handle to resize. Choose **Wide** or **Stacked** in the inspector. Changes save automatically.
4. Click **Layout settings** or an empty part of the canvas. **Manage widgets** lets you select, hide, show or remove any pin. The back arrow in the toolbar undoes the last layout edit.
5. Use **Try clicks** to interact with the canvas. For a full-size desktop preview, use **… → Try Widgets for 10 Seconds** in the menu bar. Click the menu bar icon to finish early.

<br clear="right">

**Grid** shows positioning guides. **Arrange** resets positions and sizes to centered rows. Locky reserves space for the clock and sign-in controls on the primary display. The editor approximates their positions.

## Style and interaction

![Examples of Glass, Bare, Minimal, Ink, Paper, Aurora, Terminal and Frost](docs/images/themes.png)

- **Theme** sets the default for all widgets. Override it with **Style** on any individual widget. Bare and Minimal have transparent backgrounds.
- **Accent** can follow widget colors, the wallpaper or your Mac accent, or use one shared swatch. Terminal and Minimal have fixed colors.
- **Current wallpaper** loads your primary display’s wallpaper automatically. Turning it off hides the image in the editor. Locky never changes your system wallpaper. Choosing the wallpaper accent still reads the image to extract its color.
- **Animations** controls entrances, glints, gauges, clock hands and click transitions. Locky respects Reduce Motion.
- **Lock screen clicks** enables alternate views for eight seconds. Click again to return immediately. The year widget shows days until January, contributions show the last seven days, and the focus timer toggles a real 25-minute session shared with the editor. Disable clicks to let mouse input pass through widgets.

## Widgets and data

| Group | Widgets | Source |
| --- | --- | --- |
| Time | World clock, New York, Tokyo, San Francisco, local time, week, day, month, year | Mac clock and calendar with 20 selectable world clock cities |
| Daily | Weather, focus timer, countdown, memo, steps | Weather uses city-center coordinates from the selected city, initially London, with [Open-Meteo](https://open-meteo.com/) about every 20 minutes. Steps uses sample data. |
| Mac | Battery, memory, system load, disk space, uptime, open apps, network | Local operating system readings. Memory counts active and wired pages. Load is a one-minute average. |
| GitHub | Contributions, open pull requests, review requests, unread notifications | A signed-in GitHub CLI, refreshed about every five minutes. The widgets show counts and activity, with notifications capped at 100+. |
| Apps | Now playing, Docker, Ollama, Tailscale, WARP, Slack, Linear, Claude, Codex | Local services, playback notifications and running applications. Session times include idle time. Song titles can appear on the lock screen. |

The default layout includes weather. Hide it to stop scheduled weather requests. GitHub and third-party app widgets are optional. For GitHub widgets, install `gh` in `/opt/homebrew/bin` or `/usr/local/bin` and run `gh auth login`. Local service checks use Docker Desktop's user socket, Ollama on loopback, or the installed app's CLI. Locky doesn't start those services. Use **… → Refresh Data** to retry.

## Troubleshooting and removal

| Symptom | What to check |
| --- | --- |
| No widgets | Confirm that at least one pin is visible. Try the ten-second preview. Locky runs in a signed-in session, so it cannot appear during FileVault unlock or at first login. |
| Warning triangle | Locky couldn't attach the widget panels. Quit and reopen the app. Check compatibility after a macOS update. |
| Wallpaper unavailable | Check file access for the current image, then choose **Retry**. Some dynamic backgrounds may not provide a readable still image. |
| Offline or idle | Check the service and CLI sign-in. Music may need a new playback event. |
| Unreadable layout | Locky starts with no visible widgets and saves the original data in the `design.recovery` preference before you rebuild your layout. |

Update with `git pull --ff-only` and `./install.sh`. **… → Quit Locky** stops it until you reopen it or sign in again. Run `./uninstall.sh` to unload the login agent and move the installed app to the Trash. Preferences are preserved.

## Development

| Command | Scope |
| --- | --- |
| `./build.sh` | Compile, sign and verify `.build/Locky.app` without installing |
| `./test.sh --model` | Isolated layout, recovery, provider and interaction tests without opening a window |
| `./test.sh --offscreen` | Render the editor at default and minimum sizes and check automatic wallpaper loading |
| `./test.sh` | Exercise the menu, drag, resize, styles, clicks and simulated session changes on a 1512 × 982 primary display. Other sizes and locked sessions use offscreen checks. |
| `./test.sh --providers` | Live GitHub and weather checks, local service probes and simulated playback. Requires network access and authenticated `gh`. |
| `./install.sh --test` | Run the release build and test suite without replacing your installation |

Test screenshots can contain your wallpaper. Keep `.build/` local. The screenshots above use a test layout with wallpaper display disabled.

The widget catalog and readings live in [Catalog.swift](Sources/Catalog.swift). [Layout.swift](Sources/Layout.swift) handles placement, saved layouts and undo. [Services.swift](Sources/Services.swift) handles data. [Widget.swift](Sources/Widget.swift) draws the faces and [Interaction.swift](Sources/Interaction.swift) manages click actions and nonactivating panels. The editor uses [Editor.swift](Sources/Editor.swift) and [Canvas.swift](Sources/Canvas.swift).

The [SkyLight adapter](Sources/LockSpace.swift) follows the approach demonstrated by [SkyLightWindow](https://github.com/Lakr233/SkyLightWindow). Each widget has its own non-key panel. App launch actions stay in the unlocked editor. See the [audit and verification notes](docs/audit.md) for remaining test gaps.
