#!/bin/zsh
set -eu
cd "${0:A:h:h}"
locky=${1:-.build/Locky.app/Contents/MacOS/Locky}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$locky" widgets init "$work/src"
"$locky" widgets pack "$work/src" "$work/breeze.json"
"$locky" widgets validate "$work/breeze.json"
"$locky" widgets render "$work/breeze.json" "$work/loading.png"
for name in afterglow miso orbit pressing swell; do
    "$locky" widgets init "$work/$name" "$name"
    "$locky" widgets pack "$work/$name" "$work/$name.json"
    "$locky" widgets validate "$work/$name.json"
    "$locky" widgets render "$work/$name.json" "$work/$name-wide.png"
    "$locky" widgets render "$work/$name.json" "$work/$name-stack.png" --stacked --tap 0.5,0.75
done
for name in breeze afterglow orbit pressing swell; do
    sourceDir="$work/$name"
    if [[ $name == breeze ]]; then sourceDir="$work/src"; fi
    cat Tests/Fixtures/starter-motion.js >> "$sourceDir/widget.js"
    "$locky" widgets pack "$sourceDir" "$work/$name-motion.json"
    "$locky" widgets render "$work/$name-motion.json" "$work/$name-motion.png"
done
fixture=Tests/Fixtures/interactive.json
"$locky" widgets render "$fixture" "$work/wide.png" --tap 0.25,0.25
"$locky" widgets render "$fixture" "$work/stacked.png" --stacked
"$locky" widgets render "$fixture" "$work/tapped.png" --stacked --tap 0.75,0.75
xcrun swift - "$work" <<'SWIFT'
import AppKit
let dir = URL(fileURLWithPath:CommandLine.arguments[1])
for (name, channel, height) in [("wide", 0, 82), ("stacked", 2, 162), ("tapped", 1, 162)] {
    let png = try Data(contentsOf:dir.appendingPathComponent(name + ".png"))
    let image = NSBitmapImageRep(data:png)!
    precondition(image.pixelsWide * height == image.pixelsHigh * 192, "Unexpected aspect ratio")
    let color = image.colorAt(x:image.pixelsWide/3, y:image.pixelsHigh/3)!.usingColorSpace(.sRGB)!
    let rgb = [color.redComponent, color.greenComponent, color.blueComponent]
    precondition(color.alphaComponent > 0.9 && rgb[channel] > 0.9 && rgb.reduce(0,+) < 1.5, "Unexpected pixels in \(name)")
}
SWIFT
echo 'Web rendering passed for both layouts and click targets'
