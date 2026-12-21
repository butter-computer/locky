<img src="docs/images/witty.png" width="104" alt="Wink Stack, the Witty icon">

# Witty

[![macOS checks](https://github.com/butter-computer/witty/actions/workflows/macos.yml/badge.svg)](https://github.com/butter-computer/witty/actions/workflows/macos.yml)

Witty puts interactive widgets on the lock screen of a signed-in Mac. Pick from 34 built-in widgets in the menu bar, drag them into place over your wallpaper, and try their click actions without locking your Mac.

![Witty’s layout editor with six widgets along the right edge of a green and black wallpaper, including Miso the pixel cat](docs/images/layout.png)

## Install with a coding agent

Paste this into a coding agent that can run commands **on your Mac** and read this repository.

```text
Install Witty on this Mac from https://github.com/butter-computer/witty. Read agent-install.md first and follow it. Explain the permissions and data use before installing, verify the app and watchdog, then show me how to preview my widgets. Keep my Mac unlocked.
```

The [agent installation guide](agent-install.md) covers macOS prompts, verification and removal. **Agents handling an install request should start there.** Prefer Terminal? [Install from source](#install-from-source).

Witty builds locally and runs under your account without `sudo`. The build has an ad hoc signature and no Apple notarization. Your layout stays on your Mac. The default Weather widget contacts Open-Meteo, and optional online widgets contact their own providers. [See what each widget uses](#widgets-and-data).

> [!IMPORTANT]
> Anyone at the locked Mac can read visible widgets. With clicks enabled, they can also reveal details or start and stop the focus timer. Keep sensitive information out of memos, countdown names and other public text.

## Install from source

Use a Mac running macOS 14 or later with Apple's Command Line Tools installed. Run `xcode-select --install` if needed. The deployment target is macOS 14. Lock screen support depends on private macOS APIs and can change between OS releases.

```sh
git clone https://github.com/butter-computer/witty.git
cd witty
./install.sh
```

The installer builds and signs Witty locally, runs the tests, installs `~/Applications/Witty.app` and registers a per-user login agent. Run it as your usual user. Tests may briefly show the editor and preview widgets. They leave the Mac unlocked. If you see a warning, [check the prompt guide](agent-install.md#macos-prompts) before proceeding.

Once installed, click the winking stack in the menu bar and choose **… → Try Widgets for 10 Seconds**. See [First layout](#first-layout) to change the defaults.

**Upgrading from a previous app name?** Use `./install.sh --upgrade-from` followed by the full path to your previous widget app in `~/Applications` for the first install. You can drag the app from Finder into Terminal to insert its path. Witty copies the layout and widgets, updates the JavaScript API in the copies, and archives the previous app and login job under `.build/legacy.*` after a successful launch. The original preferences and widget files stay intact. The original **LockWidgets** release still migrates automatically with `./install.sh`.

## Create widgets with an agent

Click **Agent** beside **Edit Layout** and paste the copied prompt into a coding agent on your Mac. Try “Build a weather card with a ten-hour chart. Let me switch between temperature, wind and humidity.” Pin the result in **View Catalogue → Custom** and use **Edit Layout → Try clicks** to explore it.

<img width="240" alt="Breeze wide showing London's temperature and forecast" src="docs/images/breeze.png"> <img width="240" alt="Breeze stacked with the Wind tab selected" src="docs/images/breeze-stacked.png">

**Web widgets** can draw their own HTML, CSS, SVG and canvas interfaces, animate, respond to clicks and read up to four public HTTPS JSON feeds. Witty polls while the widget is shown, even when unlocked. Review code and endpoints before rendering or installing. Keep credentials and private data out of your widgets.

The [custom widget guide](docs/custom-widgets.md) is also under **… → Custom Widget Guide**. The installed app includes [Breeze](Examples/breeze), the example above. Copy it into a new folder with `"$HOME/Applications/Witty.app/Contents/MacOS/Witty" widgets init breeze`. Agents can pack the files, render both layouts, simulate clicks and verify live data before installing.

**Native widgets** still support the [reading goal](Examples/reading-goal.json), [Paris clock](Examples/paris-clock.json) and [countdown](Examples/launch-day.json) formats. These use the built-in styles and require no scripts.

### Starter controls

![Animation and tap previews of Orbit, Swell, Breeze, Afterglow and Pressing](docs/images/starters.gif)

| Starter | Tap controls | Source |
| --- | --- | --- |
| [Breeze](Examples/breeze) | Change metrics on the left or tap a point on the forecast to inspect an hour | [Open-Meteo](https://open-meteo.com/en/docs) |
| [Orbit](Examples/orbit) | Tap the ISS to open the map or the reading to cycle altitude, speed and coordinates | [Where the ISS at](https://wheretheiss.at/w/developer) |
| [Swell](Examples/swell) | Switch coasts on the left, change units on the boat or tap the water for a dolphin jump | [Open-Meteo Marine](https://open-meteo.com/en/docs/marine-weather-api) |
| [Miso](Examples/miso) | Pet the cat for a hop and hearts, or tap the clock to change formats | Local clock |
| [Afterglow](Examples/afterglow) | Switch cities on the left or tap the sky to toggle daylight duration | [Open-Meteo](https://open-meteo.com/en/docs) |
| [Pressing](Examples/pressing) | Tap the record to go back, the title to advance or the rank to toggle automatic chart browsing | [Apple Music US chart](https://rss.marketingtools.apple.com/) |

Use `widgets init DIR NAME` to copy any starter into a new directory. The [walkthrough](docs/custom-widgets.md#try-the-collection) covers rendering and installation.

### Animated widgets

<img width="222" alt="Miso swishing its tail, waving and reacting to a tap in Witty’s live preview" src="docs/images/miso.gif">

Run `"$HOME/Applications/Witty.app/Contents/MacOS/Witty" widgets init my-cat miso` to get the editable animation source. See the [animation guide](docs/custom-widgets.md#animate-a-widget) for CSS and canvas examples. Motion is visible in **Edit Layout** and the inspector, and respects **Animations** and Reduce Motion.

## First layout

<img align="right" width="255" alt="Witty menu with pinned widgets and visibility switches" src="docs/images/menu.png">

1. Click the winking stack icon in the menu bar. Open **View Catalogue**, search by name or category, then click **+** to pin a widget.
2. Click **Back** to return to your pins. A switch hides a widget and reserves its place. Click the name to inspect it. You can keep up to ten pins, including hidden ones.
3. Choose **Edit Layout**. Drag a widget to move it and use its lower-right handle to resize. Choose **Wide** or **Stacked** in the inspector. Changes save automatically.
4. Click **Layout settings** or an empty part of the canvas. Click anywhere on **Manage Widgets** to edit, hide, show or remove pins. Choose **Add Widgets** at the top of the list to browse the catalogue. With no pins, **Add Widgets** appears directly in the sidebar. The back arrow in the toolbar undoes the last layout edit.
5. Use **Try clicks** to interact with the canvas. For a full-size desktop preview, use **… → Try Widgets for 10 Seconds** in the menu bar. Click the menu bar icon to finish early. On unlock or when the preview ends, the panels stop receiving clicks immediately and fade out together over 460 ms. Core Animation runs the fade even if the app is busy during wake-up. Turning off animations or enabling Reduce Motion skips the fade.

<br clear="right">

![Witty preview with month and year progress, uptime, GitHub activity and Miso over the current wallpaper](docs/images/preview.png)

To recreate this layout, choose **Bare** with the **Wallpaper** accent. Stack the widgets along one edge, switch Miso to **Stacked**, then turn off **Grid**. The screenshots use sample GitHub readings. Your wallpaper stays on your Mac.

**Grid** shows positioning guides. **Reset Layout** returns every pin, including hidden ones, to the default wide size in centered rows. It preserves visibility, themes and widget settings. Witty reserves space for the clock and sign-in controls on the primary display. The editor approximates their positions.

## Style and interaction

![Examples of Glass, Bare, Minimal, Ink, Paper, Aurora, Terminal and Frost](docs/images/themes.png)

- **Theme** sets the default for native widgets. Override it with **Style** on individual native widgets. Bare and Minimal have transparent backgrounds.
- **Accent** can follow widget colors, the wallpaper or your Mac accent, or use one shared swatch. Terminal and Minimal have fixed colors.
- **Current wallpaper** loads your primary display’s wallpaper automatically. Turning it off hides the image in the editor. Witty never changes your system wallpaper. Choosing the wallpaper accent still reads the image to extract its color.
- **Animations** controls catalogue transitions, widget entrances, glints, gauges, clock hands and click transitions. Witty respects Reduce Motion.
- **Lock screen clicks** enables web controls and native alternate views. Native details stay open for eight seconds. Click again to return immediately. The year widget shows days until January, contributions show the last seven days, and the focus timer toggles a real 25-minute session shared with the editor. Disable clicks to let mouse input pass through widgets.

## Widgets and data

| Group | Widgets | Source |
| --- | --- | --- |
| Time | World clock, New York, Tokyo, San Francisco, local time, week, day, month, year | Mac clock and calendar with 20 selectable world clock cities |
| Daily | Weather, focus timer, countdown, memo, steps | Weather uses city-center coordinates from the selected city, initially London, with [Open-Meteo](https://open-meteo.com/) about every 20 minutes. Steps uses sample data. |
| Mac | Battery, memory, system load, disk space, uptime, open apps, network | Local operating system readings. Memory counts active and wired pages. Load is a one-minute average. |
| GitHub | Contributions, open pull requests, review requests, unread notifications | A signed-in GitHub CLI, refreshed about every five minutes. The widgets show counts and activity, with notifications capped at 100+. |
| Apps | Now playing, Docker, Ollama, Tailscale, WARP, Slack, Linear, Claude, Codex | Local services, playback notifications and running applications. Session times include idle time. Song titles can appear on the lock screen. |

The default layout includes weather. Hide it to stop scheduled weather requests. GitHub and third-party app widgets are optional. For GitHub widgets, install `gh` in `/opt/homebrew/bin` or `/usr/local/bin` and run `gh auth login`. Local service checks use Docker Desktop's user socket, Ollama on loopback, or the installed app's CLI. Witty doesn't start those services. Use **… → Refresh Data** to retry.

## Troubleshooting and removal

| Symptom | What to check |
| --- | --- |
| No widgets | Confirm that at least one pin is visible. Try the ten-second preview. Witty runs in a signed-in session, so it cannot appear during FileVault unlock or at first login. |
| Warning triangle | Choose **… → Retry Preview**. Witty also retries a failed attachment once while locked and tries again on the next lock. Check compatibility after a macOS update. |
| Wallpaper unavailable | Check file access for the current image, then choose **Retry**. Some dynamic backgrounds may not provide a readable still image. |
| Offline or idle | Check the service and CLI sign-in. Music may need a new playback event. |
| Unreadable layout | Witty starts with no visible widgets and saves the original data in the `design.recovery` preference before you rebuild your layout. |

The per-user login agent restarts Witty after an unexpected exit. The installed app also runs **WittyWatchdog**, a separate helper that checks whether the main run loop responds. After 30 seconds without a heartbeat, it waits another five seconds. If Witty is still unresponsive, the helper ends the stalled process so macOS can restart it. Sleep and long scheduling gaps reset the check. The last saved layout returns, but an unfinished drag or other unsaved input can be lost.

Three rapid failures within two minutes pause widget loading. Use **Resume Widgets** in the menu bar to try again. A web widget that loses its renderer gets two automatic retries per minute. If the widget stops, reopen the preview after checking its code.

Update with `git pull --ff-only` and `./install.sh`. **… → Quit Witty** stops it until you reopen it or sign in again. Run `./uninstall.sh` to unload the login agent and move the installed app to the Trash. Preferences are preserved.

## Development

| Command | Scope |
| --- | --- |
| `./build.sh` | Compile, sign and verify `.build/Witty.app` without installing |
| `./test.sh --model` | Isolated layout, recovery, provider and interaction tests without opening a window |
| `./test.sh --stress` | Replay 10,000 actions, 4,000 altered inputs, 10,000 provider batches and widget library failure cases using temporary files and preferences |
| `./Scripts/check-watchdog.zsh` | After building, exercise a process freeze, a blocked main thread, a lost helper, a 31-second pause and clean quit in a temporary GUI login job. Allow about two minutes. |
| `./Scripts/check-restart.zsh` | Verify restart and clean exit in a disposable login job. Requires a signed-in graphical session. |
| `./Scripts/check-web.zsh` | After building, test the bundled starter and verify rendered pixels in both layouts and after a targeted click without network access |
| `./test.sh --profile` | Show ten click-through panels on the unlocked desktop using offline data, then dismiss them. See [resource measurements](docs/audit.md#1100-resource-measurements). |
| `./test.sh --offscreen` | Render the editor at default and minimum sizes and check wallpaper loading, renderer recovery, panel retirement and feed cancellation |
| `./test.sh` | Exercise the menu, drag, resize, styles, clicks and simulated session changes on a 1512 × 982 primary display. Other sizes and locked sessions use offscreen checks. |
| `./test.sh --providers` | Live GitHub and weather checks, local service probes and simulated playback. Requires network access and authenticated `gh`. |
| `./install.sh --test` | Run the release build and test suite without replacing your installation |

Test screenshots can contain your wallpaper. Keep `.build/` local and review images and their metadata before sharing them.

The widget catalogue and readings live in [Catalog.swift](Sources/Catalog.swift). [Layout.swift](Sources/Layout.swift) handles placement, saved layouts and undo. [Services.swift](Sources/Services.swift) handles data. [Widget.swift](Sources/Widget.swift) draws the faces and [Interaction.swift](Sources/Interaction.swift) manages click actions and nonactivating panels. The editor uses [Editor.swift](Sources/Editor.swift) and [Canvas.swift](Sources/Canvas.swift).

The [SkyLight adapter](Sources/LockSpace.swift) follows the approach demonstrated by [SkyLightWindow](https://github.com/Lakr233/SkyLightWindow). Each widget has its own non-key panel. App launch actions stay in the unlocked editor. See the [audit and verification notes](docs/audit.md) for remaining test gaps.
