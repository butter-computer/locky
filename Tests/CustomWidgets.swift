import AppKit

func checkCustomWidgets() throws {
    let fs = FileManager.default
    let root = fs.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let library = WidgetLibrary(folder: root.appendingPathComponent("Widgets", isDirectory: true))
    let suite = "com.buttercomputer.Locky.Custom." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer {
        try? fs.removeItem(at: root)
        library.reload()
        prefs.removePersistentDomain(forName: suite)
    }

    func command(_ args: String...) throws -> String {
        try WidgetCommand.execute(args, library: library)
    }
    let source = "Examples/reading-goal.json"
    let valid = try command("validate", source)
    check(valid.contains("reading-goal") && !fs.fileExists(atPath: library.folder.path), "non-mutating validation")
    for id in ["reading-goal", "launch-day", "paris-clock"] {
        _ = try command("install", "Examples/\(id).json")
    }
    let list = try command("list")
    check(list.contains("reading-goal") && list.contains("paris-clock"), "CLI catalog")
    check(library.reload() && !library.reload(), "publish changed snapshot only once")
    check(WidgetLibrary.current.widgets.count == 3, "all examples discovered")
    let kind = WidgetKind.custom("reading-goal")
    let settings = WidgetSettings(defaults: prefs)
    let stored = try JSONEncoder().encode(WidgetKind.battery)
    check(String(decoding: stored, as: UTF8.self) == "\"battery\"", "built-in storage compatibility")
    check(!settings.design.tiles.contains { $0.kind == kind }, "no automatic pins")
    settings.pin(kind)
    let saved = settings.design
    check(Design.load(prefs) == saved && saved.shown.last?.kind == kind, "custom layout round trip")
    check(kind.section == .custom && kind.title == "Reading goal" && kind.symbol == "book.fill", "custom metadata")
    let date = ISO8601DateFormatter().date(from: "2029-12-31T22:30:00Z")!
    let reading = Reading.read(kind, at: date, design: saved, data: [:])
    check(reading.value == "6 of 10" && reading.progress == 0.6, "custom progress")
    check(reading.detail(for: kind, at: date, design: saved).value == "4 left", "custom click")
    check(Reading.read(.custom("paris-clock"), at: date, design: saved, data: [:]).value == "23:30", "clock zone")
    let launch = WidgetKind.custom("launch-day")
    check(Reading.read(launch, at: date, design: saved, data: [:]).value == "1h 30m", "live countdown")
    check(
        Reading.read(launch, at: date.addingTimeInterval(5800), design: saved, data: [:]).value == "Now",
        "elapsed countdown")

    let original = try String(contentsOfFile: source, encoding: .utf8)
    let revised = root.appendingPathComponent("update.json")
    try original.replacingOccurrences(of: "6 of 10", with: "7 of 10").write(
        to: revised, atomically: true, encoding: .utf8)
    check((try? command("install", revised.path)) == nil && !library.reload(), "no accidental replacement")
    _ = try command("install", revised.path, "--replace")
    check(
        library.reload() && Reading.read(kind, at: date, design: saved, data: [:]).value == "7 of 10",
        "live update")
    check(Design.load(prefs) == saved, "updated pin keeps its layout")

    for (from, to) in [
        ("reading-goal", "../escape"), ("reading-goal", "Bad_id"), ("0.6", "2"),
        ("book.fill", "no.such.sf.symbol"), ("#83DBFF", "violet"), ("6 of 10", String(repeating: "x", count: 49)),
        ("\"version\": 1", "\"version\": 9"), ("\"detailCaption\"", "\"command\""), ("text", "code"),
    ] {
        let invalid = original.replacingOccurrences(of: from, with: to)
        check((try? CustomWidget.decode(Data(invalid.utf8))) == nil, "reject invalid \(from)")
    }
    check((try? CustomWidget.decode(Data(count: 16385))) == nil, "limit file size")
    let path = library.folder.appendingPathComponent("reading-goal.json")
    try Data("{".utf8).write(to: path)
    check(library.reload() && WidgetLibrary.current.errors.count == 1, "invalid file diagnostic")
    check(!kind.available && saved.shown.count == 5 && Design.load(prefs) == saved, "missing widget isolated")
    try fs.removeItem(at: path)
    try fs.createSymbolicLink(at: path, withDestinationURL: revised)
    check((try? WidgetLibrary.read(path)) == nil, "reject symlink reads")
    check((try? command("install", source, "--replace")) == nil, "reject symlink updates")
    try fs.removeItem(at: path)
    _ = try command("install", source)
    check(library.reload() && kind.available && saved.shown.count == 6, "restore same ID")
    settings.toggle(kind)
    check(settings.design.shown.count == 5, "hide custom widget")
    settings.remove(kind)
    check(
        settings.design.tile(kind) == nil && library.scan().widgets.count == 3, "unpin preserves installed files")
    try checkPersonalFilter(in: library, root: root)
    print("Custom widgets passed: examples, install, pinning, updates, click details, validation and recovery")
}

private func checkPersonalFilter(in library: WidgetLibrary, root: URL) throws {
    let personal = CatalogFilter.personal
    let custom = CatalogFilter.section(.custom)
    let native = personal.widgets()
    check(native.count == 3 && native == custom.widgets(), "native user files are personal")
    check(personal.widgets(matching: "  Reading GOAL ") == [.custom("reading-goal")], "personal search")
    for name in WidgetStarters.names {
        let output = root.appendingPathComponent(name + ".json")
        _ = try WebTools.pack(URL(fileURLWithPath: "Examples/" + name.lowercased()), to: output)
        let result = try WidgetCommand.execute(["install", output.path], library: library)
        check(result.contains("View All → Custom"), "starter pin instructions")
    }
    library.reload()
    check(personal.widgets() == native, "exclude all bundled starters")
    check(custom.widgets().count == 3 + WidgetStarters.names.count, "Custom includes all installed widgets")
    check(CatalogFilter.all.widgets().count == custom.widgets().count + WidgetKind.allCases.count, "All unchanged")
    check(CatalogFilter.section(.daily).widgets().contains(.weather), "Daily is independent of Personal")
    check(personal.widgets(matching: "Breeze").isEmpty, "search cannot bypass Personal")
    let original = root.appendingPathComponent("Breeze.json")
    let edited = root.appendingPathComponent("edited.json")
    var fields = try JSONSerialization.jsonObject(with: Data(contentsOf: original)) as! [String: Any]
    try JSONSerialization.data(withJSONObject: fields).write(to: edited)
    _ = try library.install(edited, replace: true)
    library.reload()
    check(personal.widgets() == native, "ignore formatting-only changes")
    fields["css"] = "main { color: gold }"
    try JSONSerialization.data(withJSONObject: fields).write(to: edited)
    let result = try WidgetCommand.execute(["install", edited.path, "--replace"], library: library)
    check(result.contains("View All → Personal"), "edited starter pin instructions")
    library.reload()
    check(personal.widgets(matching: "Breeze") == [.custom("breeze")], "same-ID edits are personal")
    _ = try library.install(original, replace: true)
    _ = try library.install(URL(fileURLWithPath: "Tests/Fixtures/interactive.json"), replace: false)
    library.reload()
    check(personal.widgets() == [.custom("interactive")] + native, "restored starter and new web widget")
    print("Personal filter passed for native and web files, all bundled starters, search, edits and restoration")
}
