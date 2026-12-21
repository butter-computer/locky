import AppKit

// Frame the artwork on the standard macOS icon canvas. Keep more of the
// silhouette at the two smallest sizes so the expression stays legible.
let source = URL(fileURLWithPath: "Artwork/WinkStack.png")
let folder = URL(fileURLWithPath: ".build/Witty.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
guard let image = NSImage(contentsOf: source), let rep = image.representations.first,
    rep.pixelsWide == 1254 && rep.pixelsHigh == 1254
else {
    fatalError("Expected the full-size WinkStack artwork")
}
image.size = NSSize(width: 1254, height: 1254)
// The source tile occupies x 91…1150, y 100…1170 measured from the top.
let tile = NSRect(x: 90, y: 83, width: 1062, height: 1072)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = points * scale
        let inset = CGFloat((points <= 32 ? points / 16 : points * 100 / 1024) * scale)
        let bounds = NSRect(x: 0, y: 0, width: size, height: size)
        guard
            let bitmap = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: bitmap)
        else { fatalError("Cannot allocate icon bitmap") }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        context.cgContext.clear(bounds)
        image.draw(in: bounds.insetBy(dx: inset, dy: inset), from: tile, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let file = folder.appendingPathComponent("icon_\(points)x\(points)\(suffix).png")
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            fatalError("PNG encoding failed")
        }
        try png.write(to: file)
    }
}
