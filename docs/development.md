# Developing Witty

Run these commands from the repository root.

| Command | Scope |
| --- | --- |
| `./build.sh` | Compile, sign and verify `.build/Witty.app` without installing |
| `./test.sh --model` | Isolated layout, recovery, provider and interaction tests without opening a window |
| `./test.sh --stress` | Replay 10,000 actions, 4,000 altered inputs, 10,000 provider batches and widget library failure cases using temporary files and preferences |
| `./Scripts/check-watchdog.zsh` | After building, exercise a process freeze, a blocked main thread, a lost helper, a 31-second pause and clean quit in a temporary GUI login job. Allow about two minutes. |
| `./Scripts/check-restart.zsh` | Verify restart and clean exit in a disposable login job. Requires a signed-in graphical session. |
| `./Scripts/check-web.zsh` | After building, test the bundled starter and verify rendered pixels in both layouts and after a targeted click without network access |
| `./test.sh --profile` | Show ten click-through panels on the unlocked desktop using offline data, then dismiss them. See [resource measurements](audit.md#1100-resource-measurements). |
| `./test.sh --offscreen` | Render the editor at default and minimum sizes and check wallpaper loading, renderer recovery, panel retirement and feed cancellation |
| `./test.sh` | Exercise the menu, drag, resize, styles, clicks and simulated session changes on a 1512 × 982 primary display. Other sizes and locked sessions use offscreen checks. |
| `./test.sh --providers` | Live GitHub and weather checks, local service probes and simulated playback. Requires network access and authenticated `gh`. |
| `./install.sh --test` | Run the release build and test suite without replacing your installation |

Test screenshots can contain your wallpaper. Keep `.build/` local and review images and their metadata before sharing them.

The widget catalogue and readings live in [Catalog.swift](../Sources/Catalog.swift). [Layout.swift](../Sources/Layout.swift) handles placement, saved layouts and undo. [Services.swift](../Sources/Services.swift) handles data. [Widget.swift](../Sources/Widget.swift) draws the faces and [Interaction.swift](../Sources/Interaction.swift) manages click actions and nonactivating panels. The editor uses [Editor.swift](../Sources/Editor.swift) and [Canvas.swift](../Sources/Canvas.swift).

The [SkyLight adapter](../Sources/LockSpace.swift) follows the approach demonstrated by [SkyLightWindow](https://github.com/Lakr233/SkyLightWindow). Each widget has its own non-key panel. App launch actions stay in the unlocked editor. See the [audit and verification notes](audit.md) for remaining test gaps.
