#!/bin/zsh -f
# Bundled with the installed app. The caller verifies the signed revision before starting this process.
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0
revision="$1"
version="$2"
build="$3"
previous="$4"
[[ "$revision" =~ '^[a-f0-9]{40}$' && "$build" == <-> && "$previous" == <-> && "$build" -gt "$previous" ]] || exit 12
xcode-select -p >/dev/null && xcrun --find swiftc >/dev/null || exit 10
work=$(mktemp -d "${TMPDIR:-/tmp}/WittyUpdate.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
git init -q --template= .
git -c http.lowSpeedLimit=1024 -c http.lowSpeedTime=45 -c fetch.fsckObjects=true \
    fetch -q --no-tags --depth=1 https://github.com/butter-computer/witty.git "$revision" || exit 11
[[ "$(git rev-parse FETCH_HEAD)" == "$revision" ]] || exit 12
git checkout -q --detach "$revision" || exit 11
[[ "$(plutil -extract CFBundleIdentifier raw Info.plist)" == com.buttercomputer.Witty &&
    "$(plutil -extract CFBundleShortVersionString raw Info.plist)" == "$version" &&
    "$(plutil -extract CFBundleVersion raw Info.plist)" == "$build" ]] || exit 12
./build.sh && ./test.sh --model || exit 13

# A separate one-shot job survives the installer unloading Witty's login job.
job=com.buttercomputer.Witty.Update
plist="$work/update.plist"
plutil -create xml1 "$plist"
plutil -insert Label -string "$job" "$plist"
plutil -insert RunAtLoad -bool true "$plist"
plutil -insert ProgramArguments -json '["/bin/zsh", "-f"]' "$plist"
plutil -insert ProgramArguments.2 -string "$work/Scripts/finish-update.zsh" "$plist"
plutil -insert ProgramArguments.3 -string "$previous" "$plist"
plutil -insert ProgramArguments.4 -string "$build" "$plist"
launchctl bootstrap "gui/$(id -u)" "$plist"
trap - EXIT
