#!/bin/zsh
# Exercise production timeouts and the actual login policy in a private, windowless job.
set -eu
cd "${0:A:h:h}"
source Scripts/session.zsh
probe="com.buttercomputer.Locky.WatchdogTest.$(uuidgen)"
scratch=$(mktemp -d)
cleanup_probe() {
    launchctl bootout "$domain/$probe" 2>/dev/null || true
    rm -rf "$scratch"
}
trap cleanup_probe EXIT
contents="$scratch/Probe.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Helpers"
cp .build/Locky.app/Contents/Helpers/LockyWatchdog "$contents/Helpers/"
cp Info.plist "$contents/"
plutil -replace CFBundleIdentifier -string "$probe" "$contents/Info.plist"
xcrun swiftc -warnings-as-errors -target "$(uname -m)-apple-macosx14.0" Sources/Watchdog.swift Tests/WatchdogProbe/main.swift -o "$contents/MacOS/Locky"
codesign --force --sign - "$scratch/Probe.app"
write_launch_agent "$scratch/test.plist" "$probe" "$contents/MacOS/Locky"
plutil -insert WorkingDirectory -string "$scratch" "$scratch/test.plist"
plutil -insert StandardErrorPath -string "$scratch/errors" "$scratch/test.plist"
fail_probe() {
    echo "$1" >&2
    cat "$scratch/errors" >&2 || true
    exit 1
}
wait_for_app() {
    local previous="$1" current
    for i in {1..220}; do
        current=$(cat "$scratch/pid" 2>/dev/null || true)
        if [[ -n "$current" && "$current" != "$previous" ]] && pgrep -P "$current" -x LockyWatchdog >/dev/null; then
            running="$current"
            return 0
        fi
        sleep 0.25
    done
    fail_probe "No responsive replacement app and helper"
}
launchctl bootstrap "$domain" "$scratch/test.plist"
wait_for_app ""
echo "Probe ready with its own watchdog"
launchctl kill SIGSTOP "$domain/$probe"
wait_for_app "$running"
echo "Recovered a fully suspended process"
touch "$scratch/block"
wait_for_app "$running"
[[ -f "$scratch/block-started" ]] || fail_probe "Main-thread stall did not start"
echo "Recovered a blocked main thread"
old=$(pgrep -P "$running" -x LockyWatchdog)
[[ "$(ps -p "$old" -o comm=)" == "$contents/Helpers/LockyWatchdog" ]] || fail_probe "Unexpected helper"
kill -KILL "$old"
sleep 7
new=$(pgrep -P "$running" -x LockyWatchdog || true)
[[ -n "$new" && "$old" != "$new" ]] || fail_probe "Missing replacement helper"
echo "Replaced a lost watchdog without restarting the app"
touch "$scratch/pause"
sleep 39
[[ -f "$scratch/resumed" && "$(cat "$scratch/resumed")" == "$running" && "$(cat "$scratch/pid")" == "$running" ]] || fail_probe "Premature restart"
echo "Survived 31 seconds of blocked UI and resumed within the confirmation window"
touch "$scratch/quit"
sleep 3
launchctl print "$domain/$probe" | grep 'last exit code = 0' || fail_probe "Clean quit failed"
[[ "$(cat "$scratch/pid")" == "$running" ]] || fail_probe "Unexpected restart after quit"
echo "Watchdog integration passed"
