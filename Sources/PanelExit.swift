import AppKit

// Keep retiring panels separate. A quick re-lock must never fade the new panels.
final class PanelExit {
    private var retiring: [TilePanel] = []
    private var timer: Timer?
    static let duration: TimeInterval = 0.22

    func begin(_ panels: [TilePanel], animated: Bool) {
        guard !panels.isEmpty else { return }
        finish()
        retiring = panels
        for panel in panels { panel.ignoresMouseEvents = true }
        guard animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            finish()
            return
        }
        let start = ProcessInfo.processInfo.systemUptime
        let tick = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            let elapsed = ProcessInfo.processInfo.systemUptime - start
            self.advance(elapsed)
        }
        timer = tick
        RunLoop.main.add(tick, forMode: .common)
    }

    private func advance(_ elapsed: TimeInterval) {
        let t = elapsed / Self.duration
        guard t < 1 else {
            finish()
            return
        }
        let opacity = (1 - t) * (1 + 0.35 * t)
        for panel in retiring { panel.alphaValue = opacity }
    }

    func finish() {
        timer?.invalidate()
        timer = nil
        for panel in retiring { panel.dismiss() }
        retiring.removeAll()
    }
}
