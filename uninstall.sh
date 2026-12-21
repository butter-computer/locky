#!/bin/zsh
set -eu
cd "${0:A:h}"
source Scripts/session.zsh
validate_install "$app" "$agent" "$label" Witty
stop_install "$label" "$app/Contents/MacOS/Witty"
if [[ -d "$app" ]]; then
    mv "$app" "$HOME/.Trash/Witty-$(date +%Y%m%d-%H%M%S)-$$.app"
fi
rm -f "$agent"
echo "Removed Witty. Your preferences are preserved."
