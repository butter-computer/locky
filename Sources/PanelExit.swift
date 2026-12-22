import AppKit
import QuartzCore

// Animate the entire layer tree (including WebKit) in the compositor. A timer on
// the app's main run loop can miss every frame while the desktop is waking up.
final class PanelExit {
    private var retiring: [TilePanel] = []
    private var generation = 0
    static let duration: TimeInterval = 0.24

    func begin(_ panels: [TilePanel], animated: Bool) {
        guard !panels.isEmpty else { return }
        finish()
        retiring = panels
        for panel in panels { panel.ignoresMouseEvents = true }
        guard animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            finish()
            return
        }

        let batch = generation
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        fade.duration = Self.duration
        fade.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 0.1, 0.35, 1)
        // Hold the final transparent frame until the main thread can retire the windows.
        fade.fillMode = .forwards
        fade.isRemovedOnCompletion = false
        CATransaction.begin()
        let cleanup = { [weak self] in
            guard let self, self.generation == batch else { return }
            self.finish()
        }
        CATransaction.setCompletionBlock(cleanup)
        // Also release retired views if a disappearing display loses the completion callback.
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.duration + 0.35, execute: cleanup)
        for panel in panels {
            panel.contentView?.layer?.add(fade, forKey: "witty.exit")
        }
        CATransaction.commit()
    }

    func finish() {
        generation += 1
        // Remove every window before tearing down any SwiftUI or WebKit content.
        for panel in retiring { panel.orderOut(nil) }
        for panel in retiring { panel.releaseContent() }
        retiring.removeAll()
    }
}
