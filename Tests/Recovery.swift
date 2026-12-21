import SwiftUI

func checkRecovery() {
    let suite = "com.buttercomputer.Witty.Recovery." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    let startup = Startup(defaults: prefs)
    let now = Date()
    for i in 0..<3 {
        check(!startup.needsRecovery(now: now.addingTimeInterval(Double(i * 15))), "allow automatic restart")
    }
    check(startup.needsRecovery(now: now.addingTimeInterval(45)), "pause after three rapid failures")
    check(!startup.needsRecovery(now: now.addingTimeInterval(200)), "expire old failures")
    check(!startup.needsRecovery(now: now), "discard future launch markers after clock changes")
    startup.clear()
    check(!startup.needsRecovery(now: now), "clean quit resets recovery")
    let a = Tile(kind: .weather)
    let b = Tile(kind: .clock)
    let invalid = [
        Design(tiles: [a, b]),
        Design(tiles: Grid.arranged([a, a])),
        Design(tiles: [a, Tile(kind: .year, width: Int.max, stacked: true)]),
        Design(tiles: [Tile(kind: .month, x: Int.min)]),
        Design(tiles: [a], target: Date(timeIntervalSinceReferenceDate: 1e200)),
        Design(tiles: [a], focusEnd: Date(timeIntervalSinceReferenceDate: 1e200)),
    ]
    for bytes in invalid.map({ try! JSONEncoder().encode($0) }) + [Data("{".utf8), Data(count: 65537)] {
        prefs.set(bytes, forKey: "design.v1")
        let settings = WidgetSettings(defaults: prefs)
        check(settings.recoveryNeeded && settings.design.tiles.isEmpty, "fail closed on damaged layout")
        settings.pin(.month)
        check(!settings.recoveryNeeded && prefs.data(forKey: "design.recovery") == bytes, "keep recovery data")
    }
    let settings = WidgetSettings(defaults: prefs)
    let text = String(repeating: "🌿東京 العربية 👩🏽‍💻e\u{301}", count: 1000)
    settings.edit {
        $0.note = text
        $0.event = text
    }
    check(
        settings.design.note == String(text.prefix(140)) && settings.design.event == String(text.prefix(60)),
        "Unicode limits")
    settings.edit { $0.note = "e" + String(repeating: "\u{301}", count: 8000) }
    check(settings.design.note.utf8.count <= 2240, "pathological combining marks")
    for _ in 0..<100 { settings.toggle(.month) }
    check(settings.history.count == 40 && settings.design.shown.count == 1, "bounded undo after repeated toggles")
    let state = settings.design
    settings.edit { $0.tiles = [a, b] }
    check(settings.design == state, "reject invalid edit")
    settings.remove(.month)
    let empty = WidgetSettings(defaults: prefs)
    check(!empty.recoveryNeeded && empty.design.tiles.isEmpty, "legitimate empty layout")
    check(Reading.duration(.infinity) == "—", "invalid duration")
    print("Recovery passed: corrupt and overlapping layouts, Unicode, bounded undo, empty state")
}
