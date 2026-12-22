#!/bin/zsh
set -eu
cd "${0:A:h}"
app=.build/Witty.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers"
xcrun clang -mmacosx-version-min=14.0 -Wall -Wextra -Werror -O2 Helpers/WittyWatchdog.c -o "$app/Contents/Helpers/WittyWatchdog"
codesign --force --sign - "$app/Contents/Helpers/WittyWatchdog"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
cp Scripts/Update.zsh "$app/Contents/Resources/"
cp docs/custom-widgets.md "$app/Contents/Resources/CustomWidgets.txt"
for starter in Breeze Afterglow Miso Orbit Pressing Swell; do
    mkdir -p "$app/Contents/Resources/$starter"
    cp "Examples/${starter:l}"/{widget.json,index.html,style.css,widget.js} "$app/Contents/Resources/$starter/"
done
xcrun swift Scripts/Iconset.swift
iconutil -c icns .build/Witty.iconset -o "$app/Contents/Resources/Witty.icns"
xcrun swiftc -j4 -O -warnings-as-errors -target "$(uname -m)-apple-macosx14.0" Sources/*.swift -o "$app/Contents/MacOS/Witty"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
echo "Built $app"
