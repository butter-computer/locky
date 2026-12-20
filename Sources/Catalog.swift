import SwiftUI

enum City: String, CaseIterable, Codable, Identifiable {
    case london = "London"
    case sf = "San Francisco"
    case ny = "New York"
    case la = "Los Angeles"
    case toronto = "Toronto"
    case delhi = "Delhi"
    case bengaluru = "Bengaluru"
    case mumbai = "Mumbai"
    case hyderabad = "Hyderabad"
    case chennai = "Chennai"
    case pune = "Pune"
    case kolkata = "Kolkata"
    case dubai = "Dubai"
    case singapore = "Singapore"
    case tokyo = "Tokyo"
    case sydney = "Sydney"
    case berlin = "Berlin"
    case paris = "Paris"
    case shanghai = "Shanghai"
    case seoul = "Seoul"
    var id: Self { self }
    var location: (String, Double, Double) {
        switch self {
        case .london: ("Europe/London", 51.51, -0.12)
        case .sf: ("America/Los_Angeles", 37.77, -122.42)
        case .ny: ("America/New_York", 40.71, -74.01)
        case .la: ("America/Los_Angeles", 34.05, -118.24)
        case .toronto: ("America/Toronto", 43.65, -79.38)
        case .delhi: ("Asia/Kolkata", 28.61, 77.21)
        case .bengaluru: ("Asia/Kolkata", 12.97, 77.59)
        case .mumbai: ("Asia/Kolkata", 19.08, 72.88)
        case .hyderabad: ("Asia/Kolkata", 17.39, 78.49)
        case .chennai: ("Asia/Kolkata", 13.08, 80.27)
        case .pune: ("Asia/Kolkata", 18.52, 73.86)
        case .kolkata: ("Asia/Kolkata", 22.57, 88.36)
        case .dubai: ("Asia/Dubai", 25.2, 55.27)
        case .singapore: ("Asia/Singapore", 1.35, 103.82)
        case .tokyo: ("Asia/Tokyo", 35.68, 139.69)
        case .sydney: ("Australia/Sydney", -33.87, 151.21)
        case .berlin: ("Europe/Berlin", 52.52, 13.4)
        case .paris: ("Europe/Paris", 48.86, 2.35)
        case .shanghai: ("Asia/Shanghai", 31.23, 121.47)
        case .seoul: ("Asia/Seoul", 37.57, 126.98)
        }
    }
}

enum SectionKind: String, CaseIterable {
    case time = "Time"
    case mac = "Mac"
    case personal = "Daily"
    case github = "GitHub"
    case apps = "Apps"
    case custom = "Custom"
}

enum BuiltinWidget: String, CaseIterable {
    case battery, weather, clock, week, year, day, month, ny, tokyo, sf, local, countdown, focus, note
    case contributions, pulls, reviews, inbox
    case memory, load, storage, uptime, running, network
    case music, docker, ollama, tailscale, warp, slack, linear, claude, codex, steps

    var details: (SectionKind, String, String, String, Int) {
        switch self {
        case .battery: (.mac, "Battery", "laptopcomputer", "Charge and power source", 0x78efb1)
        case .weather: (.personal, "Weather", "cloud.sun.fill", "Current city · Open-Meteo", 0xffcd63)
        case .clock: (.time, "World clock", "globe", "Choose from 20 cities", 0x83dbff)
        case .week: (.time, "This week", "calendar", "Seven-day calendar strip", 0xff9494)
        case .year: (.time, "Year progress", "circle.grid.3x3.fill", "52 weeks in dots", 0xc9acff)
        case .month: (.time, "Month progress", "calendar.circle", "Days left this month", 0xf89ac7)
        case .day: (.time, "Day progress", "sun.and.horizon.fill", "Time left until midnight", 0xffb36a)
        case .ny: (.time, "New York", "clock", "US Eastern time", 0x98afff)
        case .tokyo: (.time, "Tokyo", "clock", "Japan time", 0xff8398)
        case .sf: (.time, "San Francisco", "clock", "US Pacific time", 0xffc296)
        case .local: (.time, "Local time", "clock.fill", "24-hour clock", 0x91e4ee)
        case .countdown: (.personal, "Countdown", "flag.fill", "Pick a date and a title", 0xffaf84)
        case .focus: (.personal, "Focus timer", "timer", "Start a 25-minute session", 0xc3ef86)
        case .note: (.personal, "Memo", "pencil.line", "A short public note", 0xffdb72)
        case .contributions:
            (.github, "Contributions", "square.grid.3x3.fill", "Last year and activity map", 0x75ef9f)
        case .pulls: (.github, "Open pull requests", "arrow.triangle.pull", "Your open PR count", 0xb99dff)
        case .reviews: (.github, "Review requests", "eye.fill", "Open PRs waiting on you", 0x78ccff)
        case .inbox: (.github, "GitHub inbox", "tray.fill", "Unread notification count", 0xffb68b)
        case .memory: (.mac, "Memory", "memorychip", "Active and wired memory", 0x7ae6d3)
        case .load: (.mac, "System load", "cpu", "One-minute load average", 0xff9e7e)
        case .storage: (.mac, "Disk space", "internaldrive", "Available startup disk space", 0x8db6ff)
        case .uptime: (.mac, "Uptime", "power", "Time since startup", 0xccafff)
        case .running: (.mac, "Open apps", "square.stack.3d.up.fill", "Number of regular Mac apps", 0x93d2fc)
        case .network: (.mac, "Network", "wifi", "Current connection type", 0x79dcfb)
        case .music: (.apps, "Now playing", "music.note", "Spotify or Music · song title", 0xff8398)
        case .docker: (.apps, "Docker", "shippingbox.fill", "Running local containers", 0x6bbcff)
        case .ollama: (.apps, "Ollama", "brain", "Models loaded locally", 0xe4d7fe)
        case .tailscale: (.apps, "Tailscale", "circle.grid.3x3.fill", "Tailnet connection", 0xb8d3ff)
        case .warp: (.apps, "Cloudflare WARP", "cloud.fill", "Tunnel connection", 0xffae62)
        case .slack: (.apps, "Slack", "bubble.left.and.bubble.right.fill", "App session length", 0x89e6bd)
        case .linear: (.apps, "Linear", "circle.lefthalf.filled", "App session length", 0xadabff)
        case .claude: (.apps, "Claude", "sun.max.fill", "App session length", 0xffae92)
        case .codex: (.apps, "Codex", "chevron.left.forwardslash.chevron.right", "App session length", 0x94ceff)
        case .steps: (.personal, "Steps", "figure.walk", "Sample · no health data", 0xff819c)
        }
    }
}

enum WidgetKind: Hashable, Identifiable, Codable, RawRepresentable {
    case builtin(BuiltinWidget)
    case custom(String)
    var id: Self { self }
    static let allCases = BuiltinWidget.allCases.map(Self.builtin)

    static let battery = Self.builtin(.battery)
    static let weather = Self.builtin(.weather)
    static let clock = Self.builtin(.clock)
    static let week = Self.builtin(.week)
    static let year = Self.builtin(.year)
    static let day = Self.builtin(.day)
    static let month = Self.builtin(.month)
    static let ny = Self.builtin(.ny)
    static let tokyo = Self.builtin(.tokyo)
    static let sf = Self.builtin(.sf)
    static let local = Self.builtin(.local)
    static let countdown = Self.builtin(.countdown)
    static let focus = Self.builtin(.focus)
    static let note = Self.builtin(.note)
    static let contributions = Self.builtin(.contributions)
    static let pulls = Self.builtin(.pulls)
    static let reviews = Self.builtin(.reviews)
    static let inbox = Self.builtin(.inbox)
    static let memory = Self.builtin(.memory)
    static let load = Self.builtin(.load)
    static let storage = Self.builtin(.storage)
    static let uptime = Self.builtin(.uptime)
    static let running = Self.builtin(.running)
    static let network = Self.builtin(.network)
    static let music = Self.builtin(.music)
    static let docker = Self.builtin(.docker)
    static let ollama = Self.builtin(.ollama)
    static let tailscale = Self.builtin(.tailscale)
    static let warp = Self.builtin(.warp)
    static let slack = Self.builtin(.slack)
    static let linear = Self.builtin(.linear)
    static let claude = Self.builtin(.claude)
    static let codex = Self.builtin(.codex)
    static let steps = Self.builtin(.steps)

    init?(rawValue: String) {
        if let kind = BuiltinWidget(rawValue: rawValue) {
            self = .builtin(kind)
            return
        }
        guard rawValue.hasPrefix("custom:") else { return nil }
        let id = String(rawValue.dropFirst(7))
        guard CustomWidget.validID(id) else { return nil }
        self = .custom(id)
    }
    var rawValue: String {
        switch self {
        case .builtin(let kind): kind.rawValue
        case .custom(let id): "custom:" + id
        }
    }

    // Preserve the original single-string representation in design.v1.
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let kind = Self(rawValue: try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown widget ID")
        }
        self = kind
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    var available: Bool {
        if case .custom(let id) = self { return WidgetLibrary.current.widgets[id] != nil }
        return true
    }

    var details: (SectionKind, String, String, String, Int) {
        switch self {
        case .builtin(let kind): return kind.details
        case .custom(let id):
            guard let widget = WidgetLibrary.current.widgets[id] else {
                return (.custom, id, "exclamationmark.triangle", "Widget file unavailable", 0xffcc72)
            }
            let info =
                widget.type == .web
                ? ((widget.sources ?? []).isEmpty
                    ? "Web · " + widget.caption
                    : "Web · " + (URL(string: widget.sources?.first?.url ?? "")?.host ?? widget.caption))
                : widget.caption
            return (.custom, widget.title, widget.symbol, info, widget.accent)
        }
    }
    var section: SectionKind { details.0 }
    var title: String { details.1 }
    var symbol: String { details.2 }
    var info: String { details.3 }
    var accent: Color { Color(hex: details.4) }
    var appID: String? {
        switch self {
        case .slack: "com.tinyspeck.slackmacgap"
        case .linear: "com.linear"
        case .claude: "com.anthropic.claudefordesktop"
        case .codex: "com.openai.codex"
        default: nil
        }
    }
}

struct Reading: Equatable {
    var value: String
    var caption: String
    var progress: Double?
    var icon: String?
    var dots: [Int] = []
    var long = false
    var extra: String?
    var extraLabel: String?
    init(
        _ value: String, _ caption: String, _ progress: Double? = nil, icon: String? = nil, dots: [Int] = [],
        long: Bool = false, extra: String? = nil, label: String? = nil
    ) {
        self.value = value
        self.caption = caption
        self.progress = progress
        self.icon = icon
        self.dots = dots
        self.long = long
        self.extra = extra
        self.extraLabel = label
    }

    static func duration(_ seconds: Double) -> String {
        guard seconds.isFinite, let m = Int(exactly: max(0, (seconds / 60).rounded(.towardZero))) else {
            return "—"
        }
        if m >= 1440 { return "\(m/1440)d \((m/60)%24)h" }
        if m >= 60 { return "\(m/60)h \(m%60)m" }
        return "\(m)m"
    }

    static func read(_ kind: WidgetKind, at date: Date, design: Design, data: [WidgetKind: Reading]) -> Reading {
        let cal = Calendar.current
        switch kind {
        case .custom(let id):
            return WidgetLibrary.current.widgets[id]?.reading(at: date)
                ?? Reading("Unavailable", "Check widget file")
        case .clock, .ny, .sf, .tokyo, .local:
            let cities: [WidgetKind: City] = [.clock: design.zone, .ny: .ny, .sf: .sf, .tokyo: .tokyo]
            let city = cities[kind]
            var local = cal
            if let city, let zone = TimeZone(identifier: city.location.0) { local.timeZone = zone }
            let h = local.component(.hour, from: date)
            let m = local.component(.minute, from: date)
            return Reading(
                String(format: "%02d:%02d", h, m), city?.rawValue ?? "Local time", Double(h * 60 + m) / 1440)
        case .week:
            return Reading(date.formatted(.dateTime.weekday(.wide)), date.formatted(.dateTime.month(.wide).day()))
        case .year, .month, .day:
            guard
                let period = cal.dateInterval(
                    of: kind == .year ? .year : kind == .month ? .month : .day, for: date), period.duration > 0
            else { return Reading("—", kind.title) }
            let progress = date.timeIntervalSince(period.start) / period.duration
            let remaining = period.end.timeIntervalSince(date)
            let days = Int(ceil(remaining / 86400))
            let label =
                kind == .year
                ? "of \(cal.component(.year, from: date))"
                : kind == .month ? (days == 1 ? "1 day left" : "\(days) days left") : duration(remaining) + " left"
            return Reading("\(Int(progress * 100))%", label, progress)
        case .countdown:
            let n =
                cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: design.target))
                .day ?? 0
            return Reading(
                n == 0 ? "Today" : "\(abs(n))d" + (n < 0 ? " ago" : ""),
                design.event.isEmpty ? "Countdown" : design.event)
        case .focus:
            guard let end = design.focusEnd else { return Reading("25m", "Ready to focus", 1) }
            let left = end.timeIntervalSince(date)
            return left > 0
                ? Reading(
                    String(format: "%02d:%02d", Int(ceil(left)) / 60, Int(ceil(left)) % 60), "Click to stop",
                    min(1, left / 1500))
                : Reading("Done", "Take a break", 1)
        case .note:
            return Reading(design.note.isEmpty ? "Add a memo" : design.note, "Memo", long: true)
        case .steps:
            return Reading("6,480", "Steps · sample", 0.648)
        case .uptime:
            return Reading(duration(ProcessInfo.processInfo.systemUptime), "Uptime")
        default: return data[kind] ?? Reading("…", kind.title)
        }
    }
}

// Launch actions live in the unlocked editor only.
extension WidgetKind {
    var applicationURL: URL? {
        let other: [WidgetKind: String] = [
            .docker: "com.docker.docker", .ollama: "com.electron.ollama",
            .tailscale: "io.tailscale.ipn.macsys", .warp: "com.cloudflare.1dot1dot1dot1.macos",
            .music: "com.spotify.client",
        ]
        guard let id = appID ?? other[self] else { return nil }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    }
    var githubPage: URL? {
        switch self {
        case .pulls: return URL(string: "https://github.com/pulls")
        case .reviews: return URL(string: "https://github.com/pulls/review-requested")
        case .inbox: return URL(string: "https://github.com/notifications")
        case .contributions: return URL(string: "https://github.com/")
        default: return nil
        }
    }
    private static let icons: [WidgetKind: NSImage] = {
        var images = [WidgetKind: NSImage]()
        for kind in WidgetKind.allCases where kind.section == .apps && kind != .music {
            if let url = kind.applicationURL { images[kind] = NSWorkspace.shared.icon(forFile: url.path) }
        }
        return images
    }()
    var appIcon: NSImage? { Self.icons[self] }
}
