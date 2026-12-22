#!/bin/zsh -f
# This script runs only inside the updater's temporary checkout.
set -eu
work="${0:A:h:h}"
[[ "${work:t}" == WittyUpdate.???????? && -f "$work/update.plist" ]] || exit 1
cd "$work"
cleanup() {
    cd /
    rm -rf "$work"
    launchctl bootout "gui/$(id -u)/com.buttercomputer.Witty.Update"
}
trap cleanup EXIT
if ! ./install.sh --update "$1" "$2"; then
    osascript -e 'display alert "Witty couldn’t finish updating" message "Reopen Witty and try Check for Updates again." as warning giving up after 60' || true
    exit 1
fi
