import SwiftUI

enum Theme: String, Codable, CaseIterable, Identifiable {
    case glass = "Glass"
    case clear = "Bare"
    case minimal = "Minimal"
    case ink = "Ink"
    case paper = "Paper"
    case glow = "Aurora"
    case terminal = "Terminal"
    case frost = "Frost"
    var id: Self { self }

    // Keep the stored theme identifier stable across system upgrades.
    var title: String {
        #if compiler(>=6.2)
            if #available(macOS 26.0, *), self == .glass { return "Liquid Glass" }
        #endif
        return rawValue
    }
}

enum Tint: String, Codable, CaseIterable, Identifiable {
    case original = "Widget colors"
    case wallpaper = "Wallpaper"
    case system = "Mac accent"
    case mint = "Mint"
    case ice = "Ice"
    case lavender = "Lilac"
    case amber = "Amber"
    case rose = "Coral"
    var id: Self { self }
    func color(_ native: Color, _ backdrop: Color) -> Color {
        switch self {
        case .original: native
        case .wallpaper: backdrop
        case .system: Color(nsColor: .controlAccentColor)
        case .mint: Color(hex: 0x71efba)
        case .ice: Color(hex: 0x7edaff)
        case .lavender: Color(hex: 0xc1aaff)
        case .amber: Color(hex: 0xffcc72)
        case .rose: Color(hex: 0xff8595)
        }
    }
}

extension Color {
    init(hex: Int) {
        self.init(
            red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

struct Tile: Codable, Identifiable, Equatable {
    var kind: WidgetKind
    var shown = true
    var x = 52, y = 30, width = 15
    var theme: Theme?
    var stacked = false
    var id: WidgetKind { kind }
    var height: Int { stacked ? Int((Double(width) * 0.84).rounded()) : Int((Double(width) * 0.43).rounded()) }
    var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}

// Logical cells in a 3:2 stage. Letterbox on other displays so tiles never stretch.
enum Grid {
    static let size = CGSize(width: 120, height: 80)
    static let area = CGRect(x: 2, y: 4, width: 116, height: 74)
    static let clock = CGRect(x: 39, y: 4, width: 42, height: 20)
    static let login = CGRect(x: 44, y: 60, width: 32, height: 20)

    static func unit(_ size: CGSize) -> CGFloat { min(size.width / 120, size.height / 80) }
    static func dragCells(_ distance: CGFloat, unit: CGFloat) -> Int? {
        guard distance.isFinite, unit.isFinite, unit > 0 else { return nil }
        return Int(min(size.width, max(-size.width, distance / unit)).rounded())
    }

    static func point(_ tile: Tile, in size: CGSize) -> CGPoint {
        let scale = unit(size)
        return CGPoint(
            x: size.width / 2 + (tile.rect.midX - 60) * scale,
            y: size.height / 2 + (tile.rect.midY - 40) * scale)
    }

    static func valid(_ t: Tile, among others: [Tile]) -> Bool {
        let r = t.rect
        return area.contains(r) && !clock.intersects(r) && !login.intersects(r)
            && !others.contains { $0.kind != t.kind && $0.rect.insetBy(dx: -0.75, dy: -0.75).intersects(r) }
    }

    // Search outward from the proposed cell. Reserve hidden pins so toggling is reversible.
    static func place(_ proposed: Tile, among others: [Tile]) -> Tile? {
        var t = proposed
        t.width = min(26, max(11, t.width))
        let x = min(118 - t.width, max(2, t.x))
        let y = min(78 - t.height, max(4, t.y))
        for radius in 0...116 {
            for dy in -radius...radius {
                for dx in [radius - abs(dy), abs(dy) - radius] {
                    t.x = x + dx
                    t.y = y + dy
                    if valid(t, among: others) { return t }
                }
            }
        }
        return nil
    }

    static func arranged(_ input: [Tile]) -> [Tile] {
        var result: [Tile] = []
        for (index, var t) in input.enumerated() {
            let count = min(5, input.count - index / 5 * 5)
            t.width = 15
            t.stacked = false
            t.x = 60 - count * 8 + index % 5 * 16
            t.y = index < 5 ? 30 : 39
            result.append(t)
        }
        return result
    }
}

struct Design: Codable, Equatable {
    var tiles: [Tile]
    var theme: Theme = .glass
    var tint: Tint = .original
    var city: City = .london
    var zone: City = .london
    var note = "One thing at a time"
    var event = "New year"
    var target = Calendar.current.dateInterval(of: .year, for: Date())?.end ?? Date()
    var focusEnd: Date?
    var shown: [Tile] { tiles.filter { $0.shown && $0.kind.available } }
    func tile(_ kind: WidgetKind) -> Tile? { tiles.first { $0.kind == kind } }

    // A stacked tile computes its height from width. Validate *all* widths before
    // asking Grid.valid to inspect neighbors, including malformed persisted ones.
    var valid: Bool {
        guard tiles.count <= 10, Set(tiles.map(\.kind)).count == tiles.count,
            tiles.allSatisfy({ (11...26).contains($0.width) }),
            (Date.distantPast...Date.distantFuture).contains(target),
            focusEnd.map({ (Date.distantPast...Date.distantFuture).contains($0) }) ?? true
        else { return false }
        return tiles.allSatisfy { Grid.valid($0, among: tiles) }
    }

    mutating func limitText() {
        // Bound both bytes and graphemes without splitting emoji or combining marks.
        func compact(_ text: String, limit: Int) -> String {
            var result = ""
            for character in text.prefix(limit) {
                guard result.utf8.count + character.utf8.count <= limit * 16 else { break }
                result.append(character)
            }
            return result
        }
        note = compact(note, limit: 140)
        event = compact(event, limit: 60)
    }

    static func load(_ defaults: UserDefaults) -> Design {
        restore(defaults) ?? Design(tiles: [])
    }

    static func restore(_ defaults: UserDefaults) -> Design? {
        if let raw = defaults.object(forKey: "design.v1") {
            guard let data = raw as? Data, data.count <= 65536,
                var saved = try? JSONDecoder().decode(Self.self, from: data), saved.valid
            else { return nil }
            saved.limitText()
            return saved
        }
        let old = defaults.stringArray(forKey: "enabledWidgets")?.compactMap(WidgetKind.init(rawValue:))
        let kinds: [WidgetKind] =
            old == nil ? [.battery, .weather, .clock, .week, .year] : [.battery, .weather, .clock, .steps, .year]
        return Design(tiles: Grid.arranged(kinds.map { Tile(kind: $0, shown: old?.contains($0) ?? true) }))
    }
}

final class WidgetSettings: ObservableObject {
    private let defaults: UserDefaults
    @Published private(set) var design: Design
    @Published var motion: Bool { didSet { defaults.set(motion, forKey: "animateWidgets") } }
    @Published var fadeOnUnlock: Bool { didSet { defaults.set(fadeOnUnlock, forKey: "fadeOnUnlock") } }
    @Published var clicks: Bool {
        didSet {
            defaults.set(clicks, forKey: "interactiveWidgets")
            onChange?()
        }
    }
    @Published var showWallpaper: Bool { didSet { defaults.set(showWallpaper, forKey: "showWallpaper") } }
    @Published var displayAwake = true
    @Published var editorVisible = true
    var editorMotion: Bool { motion && displayAwake && editorVisible }
    @Published var previewing = false
    @Published var unavailable = false
    @Published private(set) var recoveryNeeded = false
    @Published var catalog = false
    @Published var selected: WidgetKind?
    @Published private(set) var history: [Design] = []
    var onChange: (() -> Void)?
    var onMenuResize: (() -> Void)?

    static func migrate(_ previous: [String: Any], to defaults: UserDefaults) {
        guard !defaults.bool(forKey: "migratedFromLockWidgets") else { return }
        let keys = [
            "design.v1", "enabledWidgets", "animateWidgets", "interactiveWidgets",
            "showWallpaper", "previewBookmark", "fadeOnUnlock",
        ]
        for key in keys where defaults.object(forKey: key) == nil {
            if let value = previous[key] { defaults.set(value, forKey: key) }
        }
        defaults.set(true, forKey: "migratedFromLockWidgets")
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        motion = defaults.object(forKey: "animateWidgets") as? Bool ?? true
        fadeOnUnlock = defaults.object(forKey: "fadeOnUnlock") as? Bool ?? true
        clicks = defaults.object(forKey: "interactiveWidgets") as? Bool ?? true
        showWallpaper = defaults.object(forKey: "showWallpaper") as? Bool ?? false
        if let saved = Design.restore(defaults) {
            design = saved
        } else {
            design = Design(tiles: [])
            recoveryNeeded = true
            defaults.set(defaults.object(forKey: "design.v1"), forKey: "design.recovery")
        }
    }

    private func commit(_ next: Design) {
        guard let encoded = try? JSONEncoder().encode(next) else { return }
        recoveryNeeded = false
        let resize = next.tiles.count != design.tiles.count
        design = next
        if let selected, next.tile(selected) == nil { self.selected = nil }
        defaults.set(encoded, forKey: "design.v1")
        onChange?()
        if resize { onMenuResize?() }
    }

    func edit(_ change: (inout Design) -> Void) {
        var next = design
        change(&next)
        next.limitText()
        guard design != next, next.valid else { return }
        history = Array(history.suffix(39)) + [design]
        commit(next)
    }

    func undo() { if let last = history.popLast() { commit(last) } }

    func bind<T>(_ key: WritableKeyPath<Design, T>) -> Binding<T> {
        Binding(get: { self.design[keyPath: key] }, set: { value in self.edit { $0[keyPath: key] = value } })
    }

    func toggleFocus() {
        let now = Date()
        let running = (design.focusEnd ?? .distantPast) > now
        edit { $0.focusEnd = running ? nil : now.addingTimeInterval(1500) }
    }

    func remove(_ kind: WidgetKind) { edit { $0.tiles.removeAll { $0.kind == kind } } }

    func pin(_ kind: WidgetKind) {
        if design.tile(kind) != nil {
            edit { $0.tiles.removeAll { $0.kind == kind } }
        } else if design.tiles.count < 10 {
            var t = Tile(kind: kind)
            t.x = 60 - t.width / 2
            t.y = 30
            edit { d in
                if let placed = Grid.place(t, among: d.tiles) {
                    d.tiles.append(placed)
                } else {
                    d.tiles = Grid.arranged(d.tiles + [t])
                }
            }
            selected = kind
        }
    }

    func update(_ t: Tile) {
        guard let i = design.tiles.firstIndex(where: { $0.kind == t.kind }),
            let placed = Grid.place(t, among: design.tiles)
        else { return }
        edit { $0.tiles[i] = placed }
    }

    func toggle(_ kind: WidgetKind) {
        guard var t = design.tile(kind) else { return }
        t.shown.toggle()
        update(t)
    }

    func arrange() { edit { $0.tiles = Grid.arranged($0.tiles) } }
}
