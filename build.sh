#!/bin/zsh
set -eu
cd "${0:A:h}"
app=.build/Locky.app
mkdir -p "$app/Contents/MacOS"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
cp docs/custom-widgets.md "$app/Contents/Resources/CustomWidgets.txt"
for starter in Breeze Afterglow Miso Orbit Pressing Swell; do
    mkdir -p "$app/Contents/Resources/$starter"
    cp "Examples/${starter:l}"/{widget.json,index.html,style.css,widget.js} "$app/Contents/Resources/$starter/"
done
xcrun swift Scripts/Iconset.swift
iconutil -c icns .build/Locky.iconset -o "$app/Contents/Resources/Locky.icns"
xcrun swiftc -j4 -O -warnings-as-errors -target "$(uname -m)-apple-macosx14.0" Sources/*.swift -o "$app/Contents/MacOS/Locky"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"
