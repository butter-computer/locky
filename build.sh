#!/bin/zsh
set -eu
cd "${0:A:h}"
app=.build/Locky.app
mkdir -p "$app/Contents/MacOS"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
xcrun swiftc -j4 -O -warnings-as-errors -target "$(uname -m)-apple-macosx14.0" Sources/*.swift -o "$app/Contents/MacOS/Locky"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"
