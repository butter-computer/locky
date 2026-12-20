import AppKit

enum MenuIcon {
    // Draw in points so AppKit can rasterize the template for the current screen.
    static func winkStack() -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 20), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            context.setFillColor(NSColor.black.cgColor)
            context.setStrokeColor(NSColor.black.cgColor)
            context.setLineCap(.round)

            context.translateBy(x: 0, y: -2.25)
            func card(_ bounds: CGRect, radius: CGFloat) {
                context.addPath(
                    CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
                context.fillPath()
            }
            card(CGRect(x: 1, y: 5.5, width: 15, height: 10), radius: 3)

            // Clear a narrow gap so the silhouette works on both menu bar colors.
            let front = CGRect(x: 4, y: 8.5, width: 15, height: 10.5)
            context.setBlendMode(.clear)
            card(front.insetBy(dx: -1, dy: -1), radius: 4)
            context.setBlendMode(.normal)
            card(front, radius: 3)
            context.setBlendMode(.clear)
            context.fillEllipse(in: CGRect(x: 7, y: 11, width: 2, height: 2.6))
            context.setLineWidth(1.5)
            context.move(to: CGPoint(x: 13.25, y: 12.8))
            context.addQuadCurve(to: CGPoint(x: 16.25, y: 12.8), control: CGPoint(x: 14.75, y: 10.4))
            context.move(to: CGPoint(x: 9.6, y: 15))
            context.addQuadCurve(to: CGPoint(x: 13.4, y: 15), control: CGPoint(x: 11.5, y: 17.6))
            context.strokePath()
            context.endTransparencyLayer()
            context.restoreGState()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Locky"
        return image
    }
}
