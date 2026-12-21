#!/bin/zsh
set -eu
cd "${0:A:h:h}"
witty=${1:-.build/Witty.app/Contents/MacOS/Witty}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$witty" widgets init "$work/src"
"$witty" widgets pack "$work/src" "$work/breeze.json"
"$witty" widgets validate "$work/breeze.json"
"$witty" widgets render "$work/breeze.json" "$work/loading.png"
for name in afterglow miso orbit pressing swell; do
    "$witty" widgets init "$work/$name" "$name"
    "$witty" widgets pack "$work/$name" "$work/$name.json"
    "$witty" widgets validate "$work/$name.json"
    "$witty" widgets render "$work/$name.json" "$work/$name-wide.png"
    "$witty" widgets render "$work/$name.json" "$work/$name-stack.png" --stacked --tap 0.5,0.75
done
for name in breeze afterglow orbit pressing swell; do
    sourceDir="$work/$name"
    if [[ $name == breeze ]]; then sourceDir="$work/src"; fi
    cat Tests/Fixtures/starter-motion.js >> "$sourceDir/widget.js"
    "$witty" widgets pack "$sourceDir" "$work/$name-motion.json"
    "$witty" widgets render "$work/$name-motion.json" "$work/$name-motion.png"
done
fixture=Tests/Fixtures/interactive.json
"$witty" widgets render "$fixture" "$work/wide.png" --tap 0.25,0.25
"$witty" widgets render "$fixture" "$work/stacked.png" --stacked
"$witty" widgets render "$fixture" "$work/tapped.png" --stacked --tap 0.75,0.75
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
