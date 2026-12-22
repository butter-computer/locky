#!/bin/zsh
set -eu
cd "${0:A:h}"
source Scripts/session.zsh
oldName=LockWidgets
legacy=local.nihal.LockWidgets
updating=0
if [[ $# == 3 && "$1" == --update ]]; then
    updating=1
elif [[ $# == 2 && "${1:-}" == --upgrade-from ]]; then
    oldName="${2:t:r}"
    if [[ ! "$oldName" =~ '^[A-Za-z][A-Za-z0-9]{0,39}$' || "${oldName:l}" == witty ||
          "$2" != "$HOME/Applications/$oldName.app" || ! -f "$2/Contents/Resources/CustomWidgets.txt" ||
          ! -f "$2/Contents/Resources/Miso/widget.json" || ! -x "$2/Contents/MacOS/$oldName" ]]; then
        echo "Choose the previous widget app in ~/Applications." >&2
        exit 2
    fi
    legacy="com.buttercomputer.$oldName"
elif [[ $# != 0 && ( $# != 1 || "${1:-}" != --test ) ]]; then
    echo "Usage: ./install.sh [--test | --upgrade-from PREVIOUS_APP_PATH]" >&2
    exit 2
fi
oldApp="$HOME/Applications/$oldName.app"
oldAgent="$HOME/Library/LaunchAgents/$legacy.plist"
if (( ! updating )); then
    ./build.sh
    ./test.sh
    if [[ "${1:-}" == --test ]]; then exit 0; fi
fi

validate_install "$app" "$agent" "$label" Witty
if (( updating )); then
    # The updater already built and tested this revision. Reject stale or concurrent installs.
    info=.build/Witty.app/Contents/Info.plist
    [[ "$2" == <-> && "$3" == <-> && "$3" -gt "$2" && -f "$agent" &&
        "$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")" == "$2" &&
        "$(plutil -extract CFBundleVersion raw "$info")" == "$3" &&
        "$(plutil -extract CFBundleIdentifier raw "$info")" == "$label" ]] || exit 1
else
    validate_install "$oldApp" "$oldAgent" "$legacy" "$oldName"
fi
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
stage=$(mktemp -d "$HOME/Applications/.witty.XXXXXXXX")
plist="$stage/$label.plist"
ditto .build/Witty.app "$stage/Witty.app"
codesign --verify --deep --strict "$stage/Witty.app"
write_launch_agent "$plist" "$label" "$app/Contents/MacOS/Witty"

wasLoaded=0
legacyLoaded=0
job_loaded "$label" && wasLoaded=1
if (( ! updating )) && job_loaded "$legacy"; then legacyLoaded=1; fi
rollback() {
    set +e
    if [[ ! -e "$plist" ]]; then
        stop_install "$label" "$app/Contents/MacOS/Witty"
        mv "$agent" "$plist"
    fi
    if [[ ! -e "$stage/Witty.app" ]]; then mv "$app" "$stage/Witty.app"; fi
    if [[ -e "$stage/previous" ]]; then mv "$stage/previous" "$app"; fi
    if [[ -f "$stage/previous.plist" ]]; then mv "$stage/previous.plist" "$agent"; fi
    if (( wasLoaded )) && ! job_loaded "$label"; then launchctl bootstrap "$domain" "$agent"; fi
    if (( legacyLoaded )) && ! job_loaded "$legacy"; then launchctl bootstrap "$domain" "$oldAgent"; fi
    echo "Installation failed. Staging files retained in $stage" >&2
}
trap rollback EXIT
stop_install "$label" "$app/Contents/MacOS/Witty"
if (( ! updating )); then stop_install "$legacy" "$oldApp/Contents/MacOS/$oldName"; fi
if [[ "${1:-}" == --upgrade-from ]]; then
    "$stage/Witty.app/Contents/MacOS/Witty" --upgrade-from "$oldName"
fi
if [[ -e "$app" ]]; then mv "$app" "$stage/previous"; fi
if [[ -f "$agent" ]]; then mv "$agent" "$stage/previous.plist"; fi
mv "$stage/Witty.app" "$app"
mv "$plist" "$agent"
launchctl bootstrap "$domain" "$agent"
# The app and its helper must both be running before discarding the backup.
check_watchdog() {
    local parent
    parent=$(launchctl print "$domain/$label" | awk '/^[[:space:]]*pid =/ {print $3; exit}')
    [[ -n "$parent" ]] && pgrep -P "$parent" -x WittyWatchdog >/dev/null
}
sleep 1
for i in {1..20}; do
    check_watchdog && break
    sleep 0.25
done
check_watchdog || { echo "Witty watchdog failed to start." >&2; exit 1; }
trap - EXIT

# Keep the original app and agent out of LaunchServices and the login directory.
if (( ! updating )) && [[ -e "$oldApp" || -e "$oldAgent" ]]; then
    archive=$(mktemp -d "$PWD/.build/legacy.XXXXXXXX")
    if [[ -f "$oldAgent" ]]; then mv "$oldAgent" "$archive/agent.plist"; fi
    if [[ -e "$oldApp" ]]; then mv "$oldApp" "$archive/previous.backup"; fi
    echo "Archived the previous installation in $archive"
fi
rm -rf "$stage"
echo "Installed $app"
