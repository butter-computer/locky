# Using Witty

## Upgrading

In Witty 1.13 and later, open the menu bar icon and choose **… → Check for Updates…**. Update checks are manual. GitHub widgets refresh separately. If a newer build is available, choose **Update & Restart** or **Later**.

Witty verifies the release signature, fetches that exact revision into a temporary folder, then builds and tests it locally with Apple’s Command Line Tools. This can take a few minutes. You can close the update window while it works. Witty restarts with your layout, preferences and custom widgets intact. Your original source folder stays untouched. A failed build leaves the current app in place. If the new login job or watchdog fails to start, the installer attempts to restore the previous version.

**Older versions or manual updates** — Open Terminal in the folder you cloned, on the `main` branch, and run

```sh
git pull --ff-only && ./install.sh
```

The installer builds and tests the update, then restarts Witty with your saved layout, settings and custom widgets. If you no longer have the folder, [clone and install again](../README.md#install) or [ask your coding agent to update Witty](../agent-install.md#update-witty).

### Migrating from a previous name

If you installed Witty under a previous name, use `./install.sh --upgrade-from` followed by the full path to your previous widget app in `~/Applications` for the first install. You can drag the app from Finder into Terminal to insert its path. Witty copies the layout and widgets, updates the JavaScript API in the copies, and archives the previous app and login job under `.build/legacy.*` after a successful launch. The original preferences and widget files stay intact. The original **LockWidgets** release still migrates automatically with `./install.sh`.

## First layout

<img align="right" width="255" alt="Witty menu with pinned widgets and visibility switches" src="images/menu.png">

1. Click the winking stack icon in the menu bar. Open **View Catalogue**, search by name or category, then click **+** to pin a widget.
2. Click **Back** to return to your pins. A switch hides a widget and reserves its place. Click the name to inspect it. You can keep up to ten pins, including hidden ones.
3. Choose **Edit Layout**. Drag a widget to move it and use its lower-right handle to resize. Choose **Wide** or **Stacked** in the inspector. Changes save automatically.
4. Click **Layout settings** or an empty part of the canvas. Click anywhere on **Manage Widgets** to edit, hide, show or remove pins. Choose **Add Widgets** at the top of the list to browse the catalogue. With no pins, **Add Widgets** appears directly in the sidebar. The back arrow in the toolbar undoes the last layout edit.
5. Use **Try clicks** to interact with the canvas. For a full-size desktop preview, use **… → Try Widgets for 10 Seconds** in the menu bar. Click the menu bar icon to finish early. The preview uses your **Fade on unlock** setting.

<br clear="right">

![Witty preview with month and year progress, uptime, GitHub activity and Miso over the current wallpaper](images/preview.png)

To recreate this layout, choose **Bare** with the **Wallpaper** accent. Stack the widgets along one edge, switch Miso to **Stacked**, then turn off **Grid**. The screenshots use sample GitHub readings. Your wallpaper stays on your Mac.

**Grid** shows positioning guides. **Reset Layout** returns every pin, including hidden ones, to the default wide size in centered rows. It preserves visibility, themes and widget settings. Witty reserves space for the clock and sign-in controls on the primary display. The editor approximates their positions.

## Style and interaction

![Examples of Liquid Glass, Bare, Minimal, Ink, Paper, Aurora, Terminal and Frost](images/themes.png)

- **Liquid Glass** uses [Apple’s system material](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) on macOS 26 or later when built with the macOS 26 SDK or newer and Swift 6.2 or later. Earlier systems and toolchains use **Glass** with a translucent system material. Web widgets draw their own backgrounds.
- **Theme** sets the default for native widgets. Override it with **Style** on individual native widgets. Bare and Minimal have transparent backgrounds.
- **Accent** can follow widget colors, the wallpaper or your Mac accent, or use one shared swatch. Terminal and Minimal have fixed colors.
- **Current wallpaper** loads your primary display’s wallpaper automatically. Turning it off hides the image in the editor. Witty never changes your system wallpaper. Choosing the wallpaper accent still reads the image to extract its color.
- **Animations** controls catalogue transitions, widget entrances, glints, gauges, clock hands and click transitions. Witty respects Reduce Motion.
- **Fade on unlock** in **Edit Layout → Layout settings** fades all widgets out together in 240 ms. Turn it off to remove them as soon as Witty receives the unlock signal, while keeping other animations. Turning off **Animations** or enabling Reduce Motion also skips the fade.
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

**… → Quit Witty** stops it until you reopen it or sign in again. Run `./uninstall.sh` to unload the login agent and move the installed app to the Trash. Preferences are preserved.

## Create widgets with an agent

Click **Agent** beside **Edit Layout** and paste the copied prompt into a coding agent on your Mac. Try “Build a weather card with a ten-hour chart. Let me switch between temperature, wind and humidity.” Pin the result in **View Catalogue → Custom** and use **Edit Layout → Try clicks** to explore it.

<img width="240" alt="Breeze wide showing London's temperature and forecast" src="images/breeze.png"> <img width="240" alt="Breeze stacked with the Wind tab selected" src="images/breeze-stacked.png">

**Web widgets** can draw their own HTML, CSS, SVG and canvas interfaces, animate, respond to clicks and read up to four public HTTPS JSON feeds. Witty polls while the widget is shown, even when unlocked. Review code and endpoints before rendering or installing. Keep credentials and private data out of your widgets.

The [custom widget guide](custom-widgets.md) is also under **… → Custom Widget Guide**. The installed app includes [Breeze](../Examples/breeze), the example above. Copy it into a new folder with `"$HOME/Applications/Witty.app/Contents/MacOS/Witty" widgets init breeze`. Agents can pack the files, render both layouts, simulate clicks and verify live data before installing.

**Native widgets** still support the [reading goal](../Examples/reading-goal.json), [Paris clock](../Examples/paris-clock.json) and [countdown](../Examples/launch-day.json) formats. These use the built-in styles and require no scripts.

### Starter controls

![Animation and tap previews of Orbit, Swell, Breeze, Afterglow and Pressing](images/starters.gif)

| Starter | Tap controls | Source |
| --- | --- | --- |
| [Breeze](../Examples/breeze) | Change metrics on the left or tap a point on the forecast to inspect an hour | [Open-Meteo](https://open-meteo.com/en/docs) |
| [Orbit](../Examples/orbit) | Tap the ISS to open the map or the reading to cycle altitude, speed and coordinates | [Where the ISS at](https://wheretheiss.at/w/developer) |
| [Swell](../Examples/swell) | Switch coasts on the left, change units on the boat or tap the water for a dolphin jump | [Open-Meteo Marine](https://open-meteo.com/en/docs/marine-weather-api) |
| [Miso](../Examples/miso) | Pet the cat for a hop and hearts, or tap the clock to change formats | Local clock |
| [Afterglow](../Examples/afterglow) | Switch cities on the left or tap the sky to toggle daylight duration | [Open-Meteo](https://open-meteo.com/en/docs) |
| [Pressing](../Examples/pressing) | Tap the record to go back, the title to advance or the rank to toggle automatic chart browsing | [Apple Music US chart](https://rss.marketingtools.apple.com/) |

Use `widgets init DIR NAME` to copy any starter into a new directory. The [walkthrough](custom-widgets.md#try-the-collection) covers rendering and installation.

### Animated widgets

<img width="222" alt="Miso swishing its tail, waving and reacting to a tap in Witty’s live preview" src="images/miso.gif">

Run `"$HOME/Applications/Witty.app/Contents/MacOS/Witty" widgets init my-cat miso` to get the editable animation source. See the [animation guide](custom-widgets.md#animate-a-widget) for CSS and canvas examples. Motion is visible in **Edit Layout** and the inspector, and respects **Animations** and Reduce Motion.
