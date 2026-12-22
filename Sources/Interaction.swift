import SwiftUI

// Secondary faces only use data that belongs to the visible widget.
extension Reading {
    func detail(for kind: WidgetKind, at date: Date, design: Design) -> Reading {
        if let extra {
            return Reading(
                extra, extraLabel ?? kind.title, progress, icon: icon, dots: dots, long: extra.count > 12)
        }
        let calendar = Calendar.current
        switch kind {
        case .month:
            let day = calendar.component(.day, from: date)
            let days = calendar.range(of: .day, in: .month, for: date)?.count ?? day
            return Reading("\(day)/\(days)", date.formatted(.dateTime.month(.wide)), progress)
        case .year:
            guard let end = calendar.dateInterval(of: .year, for: date)?.end else { return self }
            let left = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: end).day ?? 0
            return Reading("\(left)d", "Until next year", 1 - (progress ?? 0))
        case .week:
            let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: date)
            return Reading("W\(week)", date.formatted(.dateTime.weekday(.wide)))
        case .day:
            return Reading(
                Self.duration(date.timeIntervalSince(calendar.startOfDay(for: date))), "Since midnight", progress)
        case .clock, .ny, .sf, .tokyo, .local:
            let minutes = Int(((progress ?? 0) * 1440).rounded())
            let hour = minutes / 60
            return Reading(
                String(format: "%d:%02d", hour % 12 == 0 ? 12 : hour % 12, minutes % 60),
                (hour < 12 ? "AM" : "PM") + " · " + caption, progress)
        case .weather:
            if let number = Double(value.replacingOccurrences(of: "°C", with: "")) {
                return Reading("\(Int((number*1.8+32).rounded()))°F", caption, icon: icon)
            }
        case .battery:
            if let progress {
                return Reading(
                    "\(Int(((1-progress)*100).rounded()))%", "Until full", 1 - progress, icon: "battery.100")
            }
        case .contributions:
            if !dots.isEmpty {
                return Reading(String(dots.suffix(7).reduce(0, +)), "Last 7 days", dots: Array(dots.suffix(7)))
            }
        case .uptime:
            var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
            var stamp = timeval()
            var bytes = MemoryLayout<timeval>.size
            if sysctl(&mib, 2, &stamp, &bytes, nil, 0) == 0 {
                let boot = Date(timeIntervalSince1970: TimeInterval(stamp.tv_sec))
                return Reading(
                    boot.formatted(date: .omitted, time: .shortened),
                    "Boot · " + boot.formatted(.dateTime.month(.abbreviated).day()))
            }
        case .countdown:
            return Reading(
                design.target.formatted(.dateTime.month(.abbreviated).day()),
                design.target.formatted(.dateTime.year().weekday(.abbreviated)))
        case .note:
            return Reading("Hidden", "Click to reveal", icon: "eye.slash")
        case .music:
            return Reading(caption, value == "Paused" || value == "Idle" ? value : "Playing", icon: "waveform")
        case .steps:
            return Reading("3,520", "To goal · demo", 0.352)
        case .memory:
            let gb = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
            return Reading(String(format: "%.1f GB", gb * (progress ?? 0)), "Of \(Int(gb)) GB RAM", progress)
        case .load:
            return Reading("\(ProcessInfo.processInfo.processorCount)", "CPU cores")
        case .network:
            return Reading(
                value == "Offline" ? "Offline" : "Online", "Connection",
                icon: value == "Offline" ? "wifi.slash" : "checkmark.circle")
        case .running:
            let n = NSWorkspace.shared.runningApplications.filter {
                $0.activationPolicy == .regular && $0.isHidden
            }.count
            return Reading(String(n), "Hidden apps")
        case .focus:
            return Reading("25 min", "Focus session", progress)
        default: break
        }
        return Reading(value, kind.title == caption ? kind.info : kind.title, progress, icon: icon)
    }
}

final class TouchState: ObservableObject {
    @Published var pressed = false
    @Published var hovered = false
    @Published var flipped = false
    @Published var webTap: WebTap?
    private var reset: Timer?

    func clear() {
        reset?.invalidate()
        reset = nil
        pressed = false
        hovered = false
        flipped = false
        webTap = nil
    }

    func click(_ tile: Tile, settings: WidgetSettings, point: CGPoint = CGPoint(x: 0.5, y: 0.5)) {
        guard settings.clicks, settings.design.tile(tile.kind)?.shown == true else { return }
        if tile.kind.webWidget != nil {
            webTap = WebTap(point: point)
            return
        }
        if tile.kind == .focus {
            settings.toggleFocus()
            return
        }
        reset?.invalidate()
        flipped.toggle()
        if flipped {
            reset = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
                self?.flipped = false
            }
        }
    }
    deinit { reset?.invalidate() }
}

struct LiveFace: View {
    let tile: Tile
    @ObservedObject var settings: WidgetSettings
    @ObservedObject var feed: Feed
    @ObservedObject var touch: TouchState
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var entered = false
    @State private var shimmer = false
    var inEditor = false
    var animate: Bool {
        settings.motion && settings.displayAwake && (!inEditor || settings.editorVisible) && !reduce
    }
    var body: some View {
        if let web = tile.kind.webWidget {
            WebTile(
                widget: web, tile: settings.design.tile(tile.kind) ?? tile, motion: animate,
                interactive: settings.clicks, hovered: settings.clicks && touch.hovered,
                pressed: settings.clicks && touch.pressed, tap: touch.webTap
            )
            .allowsHitTesting(false).clipped()
        } else {
            nativeFace
        }
    }

    private var nativeFace: some View {
        let d = settings.design
        let detail = touch.flipped && settings.clicks
        let current = d.tile(tile.kind) ?? tile
        let glints = animate && (current.theme ?? d.theme) != .glass
        let index = d.shown.firstIndex(where: { $0.kind == tile.kind }) ?? 0
        let clock = animate && [WidgetKind.clock, .local, .ny, .sf, .tokyo].contains(tile.kind)
        let timer = tile.kind == .focus && (d.focusEnd ?? .distantPast) > Date()
        return TimelineView(
            .periodic(
                from: Calendar.current.dateInterval(of: .minute, for: Date())?.start ?? Date(),
                by: settings.displayAwake && (!inEditor || settings.editorVisible) && (timer || clock) ? 1 : 60)
        ) { tick in
            let front = Reading.read(tile.kind, at: tick.date, design: d, data: feed.values)
            let shown = detail ? front.detail(for: tile.kind, at: tick.date, design: d) : front
            WidgetFace(
                tile: current, design: d, reading: shown, date: tick.date, wallpaper: feed.wallpaper.color,
                detail: detail, shimmer: shimmer && glints, moving: animate
            )
            .id(detail)
            .transition(
                animate
                    ? .asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 5)),
                        removal: .opacity.combined(with: .offset(y: -5))) : .identity
            )
            .animation(animate ? .easeOut(duration: 0.22) : nil, value: shown.value)
        }
        .scaleEffect(animate ? (!entered ? 0.96 : touch.pressed ? 0.96 : touch.hovered ? 1.018 : 1) : 1)
        .opacity(!entered && animate ? 0 : 1)
        .animation(animate ? .easeOut(duration: 0.2).delay(Double(index) * 0.01) : nil, value: entered)
        .animation(animate ? .easeOut(duration: 0.19) : nil, value: detail)
        .animation(animate ? .spring(duration: 0.21, bounce: 0.23) : nil, value: touch.pressed)
        .animation(animate ? .easeOut(duration: 0.16) : nil, value: touch.hovered)
        .onAppear { entered = true }
        .task(id: glints) {
            guard glints else {
                shimmer = false
                return
            }
            do {
                try await Task.sleep(for: .milliseconds(650 + index * 1100))
                while !Task.isCancelled {
                    shimmer = true
                    try await Task.sleep(for: .milliseconds(950))
                    shimmer = false
                    try await Task.sleep(for: .seconds(11))
                }
            } catch {}
        }
        .environment(\.colorScheme, .dark)
    }
}

// The only input surface is the widget's rectangle. No global event monitors or keyboard focus.
final class TilePanel: NSPanel {
    let kind: WidgetKind
    let touch = TouchState()
    private let settings: WidgetSettings
    private let host: NSHostingView<LiveFace>
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(tile: Tile, settings: WidgetSettings, feed: Feed) {
        kind = tile.kind
        self.settings = settings
        host = NSHostingView(rootView: LiveFace(tile: tile, settings: settings, feed: feed, touch: touch))
        super.init(
            contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .white.withAlphaComponent(0.004)
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = !settings.clicks
        isMovable = false
        canBecomeVisibleWithoutLogin = true
        collectionBehavior = [.stationary, .ignoresCycle, .fullScreenAuxiliary]
        level = .screenSaver
        animationBehavior = .none
        host.sizingOptions = []
        host.wantsLayer = true
        contentView = host
        host.addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self,
                userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { touch.hovered = true }
    override func mouseExited(with event: NSEvent) { touch.hovered = false }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            touch.pressed = settings.clicks && host.bounds.contains(event.locationInWindow)
        case .leftMouseUp:
            let location = host.convert(event.locationInWindow, from: nil)
            let inside = host.bounds.contains(location)
            if touch.pressed && inside, let tile = settings.design.tile(kind) {
                let y = location.y / host.bounds.height
                let point = CGPoint(x: location.x / host.bounds.width, y: host.isFlipped ? y : 1 - y)
                touch.click(tile, settings: settings, point: point)
            }
            touch.pressed = false
        default: super.sendEvent(event)
        }
    }

    func dismiss() {
        orderOut(nil)
        releaseContent()
    }

    func releaseContent() {
        touch.clear()
        contentView = nil
    }

    func position(_ tile: Tile, screen: NSRect) {
        let unit = Grid.unit(screen.size)
        let center = Grid.point(tile, in: screen.size)
        let w = CGFloat(tile.width) * unit
        let h = CGFloat(tile.height) * unit
        let rect = CGRect(
            x: screen.minX + center.x - w / 2, y: screen.maxY - center.y - h / 2, width: w, height: h)
        if frame != rect.integral { setFrame(rect.integral, display: true) }
    }
}
