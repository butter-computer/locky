#!/bin/zsh
set -eu
cd "${0:A:h}"
source Scripts/session.zsh
validate_install "$app" "$agent" "$label" Locky
stop_install "$label" "$app/Contents/MacOS/Locky"
if [[ -d "$app" ]]; then
    mv "$app" "$HOME/.Trash/Locky-$(date +%Y%m%d-%H%M%S)-$$.app"
fi
rm -f "$agent"
echo "Removed Locky. Your preferences are preserved."
