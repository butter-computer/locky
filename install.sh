#!/bin/zsh
set -eu
cd "${0:A:h}"
source Scripts/session.zsh
[[ $# == 0 || ( $# == 1 && "$1" == --test ) ]] || { echo "Usage: ./install.sh [--test]" >&2; exit 2; }
./build.sh
./test.sh
if [[ "${1:-}" == --test ]]; then exit 0; fi

legacy=local.nihal.LockWidgets
oldApp="$HOME/Applications/LockWidgets.app"
oldAgent="$HOME/Library/LaunchAgents/$legacy.plist"
validate_install "$app" "$agent" "$label" Locky
validate_install "$oldApp" "$oldAgent" "$legacy" LockWidgets
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
stage=$(mktemp -d "$HOME/Applications/.locky.XXXXXXXX")
plist="$stage/$label.plist"
ditto .build/Locky.app "$stage/Locky.app"
codesign --verify --deep --strict "$stage/Locky.app"
write_launch_agent "$plist" "$label" "$app/Contents/MacOS/Locky"

wasLoaded=0
legacyLoaded=0
job_loaded "$label" && wasLoaded=1
job_loaded "$legacy" && legacyLoaded=1
rollback() {
    set +e
    if [[ ! -e "$plist" ]]; then
        stop_install "$label" "$app/Contents/MacOS/Locky"
        mv "$agent" "$plist"
    fi
    if [[ ! -e "$stage/Locky.app" ]]; then mv "$app" "$stage/Locky.app"; fi
    if [[ -e "$stage/previous" ]]; then mv "$stage/previous" "$app"; fi
    if [[ -f "$stage/previous.plist" ]]; then mv "$stage/previous.plist" "$agent"; fi
    if (( wasLoaded )) && ! job_loaded "$label"; then launchctl bootstrap "$domain" "$agent"; fi
    if (( legacyLoaded )) && ! job_loaded "$legacy"; then launchctl bootstrap "$domain" "$oldAgent"; fi
    echo "Installation failed. Staging files retained in $stage" >&2
}
trap rollback EXIT
stop_install "$label" "$app/Contents/MacOS/Locky"
stop_install "$legacy" "$oldApp/Contents/MacOS/LockWidgets"
if [[ -e "$app" ]]; then mv "$app" "$stage/previous"; fi
if [[ -f "$agent" ]]; then mv "$agent" "$stage/previous.plist"; fi
mv "$stage/Locky.app" "$app"
mv "$plist" "$agent"
launchctl bootstrap "$domain" "$agent"
# The app and its helper must both be running before discarding the backup.
check_watchdog() {
    local parent
    parent=$(launchctl print "$domain/$label" | awk '/^[[:space:]]*pid =/ {print $3; exit}')
    [[ -n "$parent" ]] && pgrep -P "$parent" -x LockyWatchdog >/dev/null
}
sleep 1
for i in {1..20}; do
    check_watchdog && break
    sleep 0.25
done
check_watchdog || { echo "Locky watchdog failed to start." >&2; exit 1; }
trap - EXIT

# Keep the original app and agent out of LaunchServices and the login directory.
if [[ -e "$oldApp" || -e "$oldAgent" ]]; then
    archive=$(mktemp -d "$PWD/.build/legacy.XXXXXXXX")
    if [[ -f "$oldAgent" ]]; then mv "$oldAgent" "$archive/agent.plist"; fi
    if [[ -e "$oldApp" ]]; then mv "$oldApp" "$archive/LockWidgets.backup"; fi
    echo "Archived the previous installation in $archive"
fi
rm -rf "$stage"
echo "Installed $app"
