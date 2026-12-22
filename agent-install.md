# Install Witty with a coding agent

Use a coding agent that can run commands on your Mac and access [butter-computer/witty](https://github.com/butter-computer/witty). A cloud workspace alone cannot install an app in your Mac login session.

**For the agent** — If the user asked to install Witty, explain the points below in plain language before running the installer. Then perform the install and verification yourself. Leave macOS approvals to the user and keep the Mac unlocked.

Already installed? [Update Witty](#update-witty).

## What to tell the user

> I’ll build Witty from source on your Mac and install it in your Applications folder. It runs under your account, starts at login and uses a small helper to detect freezes so macOS can restart it. You can quit or remove it. The build is signed locally without an Apple Developer ID or notarization.
>
> Your layout, custom widget files and wallpaper preview stay on your Mac. Weather uses the selected city’s coordinates, initially London, to fetch a forecast from Open-Meteo. You can hide Weather to stop those requests. Optional GitHub and web widgets also contact their providers, even while the Mac is unlocked.
>
> Anyone at the lock screen can see your widgets and, by default, click them. Keep private details off the lock screen. You can turn off **Lock screen clicks** in **Edit Layout → Layout settings**.

## macOS prompts

| What you see | What it means and what to do |
| --- | --- |
| Apple Command Line Tools installer | These are Apple's compilers and Git. If missing, the user can review and complete [Apple's installer](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools). |
| Background item added | Witty registers a login job for this account. Its watchdog monitors Witty's main loop through a local pipe. Review it under **System Settings → General → [Login Items & Extensions](https://support.apple.com/en-euro/guide/mac-help/mh15189/27/mac/27)**. The label varies by macOS version. |
| Developer cannot be verified | The build uses an ad hoc signature. Signature verification checks the local bundle's integrity. It cannot identify the publisher. If the user trusts the source and recognizes this exact build, they can review [Apple's guidance](https://support.apple.com/en-us/102445) and decide whether to use **System Settings → Privacy & Security → Open Anyway** for Witty. |
| File or folder access | Check which app and path the prompt names. The coding agent needs a writable checkout and access to the per-user install locations below. Witty can read the current wallpaper file for preview or accent color. These features are optional. |
| Malware, damage, a managed-device restriction or an unexpected permission | Stop and report the exact message. Do not override it. Witty's normal install requires no `sudo`, Full Disk Access, Accessibility, Input Monitoring or Screen Recording permission. |

Never disable Gatekeeper, strip quarantine flags, change system security settings or request passwords or tokens in chat. The agent's own permissions are separate from Witty's.

## 1. Check the Mac and get the source

Use a signed-in desktop session on macOS 14 or later. Witty uses a private macOS windowing API, so compatibility can change with OS updates. It works after sign-in and cannot appear at FileVault unlock or the first login screen.

```sh
sw_vers -productVersion
xcode-select -p
xcrun --find swiftc
xcrun --find clang
```

If the tools are missing, run `xcode-select --install`, let the user complete the Apple dialog, then repeat the checks. A working Xcode toolchain is also sufficient.

From a writable folder, clone the repo if needed. Reuse an existing trusted checkout without overwriting local edits. If GitHub denies access, have the user sign in through their normal Git client or obtain repository access.

```sh
git clone https://github.com/butter-computer/witty.git
cd witty
```

## 2. Install

For a first upgrade from a previous app name, use [the migration option](docs/guide.md#migrating-from-a-previous-name) in place of the plain install command below. Use only the previous widget app from this project.

From the repository root, check the revision and review [install.sh](install.sh), [build.sh](build.sh) and [the login job setup](Scripts/session.zsh). Run as the signed-in user.

```sh
git status --short --branch
git rev-parse HEAD
./install.sh
```

The installer builds, signs and tests the app. Preview windows may briefly take focus. Tests can save images containing the wallpaper under `.build/`. Keep that folder private. The default Weather widget can make a request during testing or first launch.

On success, the installer starts `~/Applications/Witty.app` through `~/Library/LaunchAgents/com.buttercomputer.Witty.plist`. An existing Witty installation restarts with its saved preferences. For future updates, open **Witty → … → Check for Updates…** in the menu bar.

If the installer fails, report the failed step and any staging path. Preserve backups and resolve the cause before retrying. Do not skip failed tests or replace unrelated files. For a build and test run without installing, use `./install.sh --test`.

## 3. Verify and hand off

Run this block after a successful install. It checks the installed signature, reads the version, finds the app's login job and confirms that its own watchdog is running.

```sh
(
  set -eu
  app="$HOME/Applications/Witty.app"
  codesign --verify --deep --strict "$app"
  plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist"
  job=$(launchctl print "gui/$(id -u)/com.buttercomputer.Witty")
  pid=$(printf '%s\n' "$job" | awk '$1 == "pid" && $2 == "=" {print $3; exit}')
  test -n "$pid"
  test "$(ps -p "$pid" -o comm=)" = "$app/Contents/MacOS/Witty"
  pgrep -P "$pid" -x WittyWatchdog
)
```

Expect a zero exit status, a version and the helper's process ID. If any check fails, use [Troubleshooting](docs/guide.md#troubleshooting-and-removal). Report what passed and what remains unverified.

Tell the user the installed version, where you kept the checkout and how to get started.

1. Click the **winking stack** in the menu bar, then **… → Try Widgets for 10 Seconds** for an unlocked preview.
2. Use **View Catalogue** to pin widgets, the switches to hide them and **Edit Layout** to move them. Settings save automatically. The [first layout guide](docs/guide.md#first-layout) shows the controls.
3. **… → Quit Witty** stops it until reopened or the next login. To remove the app and login job, run `./uninstall.sh` from the checkout. Preferences and files in `~/Library/Application Support/Witty/Widgets/` remain.

Leave the user's pins, account connections and custom widgets alone unless requested. The in-app **Agent** button is for [creating widgets](docs/custom-widgets.md) after installation.

## Update Witty

With Witty 1.13 or later, choose **… → Check for Updates… → Update & Restart** in the menu bar. Witty builds the signed revision in a temporary folder and leaves your checkout alone.

For older versions or a manual update, paste this into a coding agent on the Mac where Witty is installed.

```text
Update Witty from https://github.com/butter-computer/witty using the Update Witty section of agent-install.md. Keep my layout, widget files and local edits. Verify the running app and watchdog without locking my Mac.
```

For the agent, reuse the original checkout. Confirm that `git remote get-url origin` points to `butter-computer/witty`, the branch is `main` and `git status --short` is empty. If the checkout is missing, modified, on another branch or diverged, use a fresh clone in a separate folder. Leave the original checkout alone.

```sh
git pull --ff-only
```

Check that `git rev-parse HEAD` matches `git rev-parse origin/main`. Review the updated install scripts and follow **2. Install** with the normal `./install.sh` command. Skip the migration option for routine updates. Complete **3. Verify and hand off** and report the installed version and commit. Installed custom widgets remain separate from bundled examples.
