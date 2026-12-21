import AppKit

private struct Replay {
    var seed: UInt64 = 0x10c4
    mutating func index(_ bound: Int) -> Int {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((seed >> 32) % UInt64(bound))
    }

    mutating func coordinate() -> Int {
        switch index(8) {
        case 0: Int.min
        case 1: Int.max
        default: index(170) - 25
        }
    }
}

func runStress() {
    setbuf(stdout, nil)
    let suite = "com.buttercomputer.Locky.Stress." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    do { try stressLibrary() } catch { check(false, "Library stress failed — \(error)") }
    var replay = Replay()
    let settings = WidgetSettings(defaults: defaults)
    let kinds = WidgetKind.allCases + [.custom("missing")]
    let touch = TouchState()
    for step in 1...10000 {
        let tiles = settings.design.tiles
        let kind = kinds[replay.index(kinds.count)]
        if tiles.isEmpty {
            settings.pin(kind)
        } else {
            var tile = tiles[replay.index(tiles.count)]
            switch replay.index(15) {
            case 0...3: settings.pin(kind)
            case 4: settings.remove(tile.kind)
            case 5: settings.toggle(tile.kind)
            case 6: settings.undo()
            case 7: settings.arrange()
            case 8: settings.clicks.toggle()
            case 9: touch.click(tile, settings: settings)
            case 10: settings.edit { $0.note = String(repeating: "👩🏽‍💻東京", count: replay.index(150)) }
            default:
                tile.x = replay.coordinate()
                tile.y = replay.coordinate()
                tile.width = replay.coordinate()
                tile.stacked.toggle()
                settings.update(tile)
            }
        }
        check(settings.design.valid && settings.history.count <= 40, "invalid design at step \(step)")
        if let selected = settings.selected {
            check(settings.design.tile(selected) != nil, "stale selection at step \(step)")
        }
        if step % 50 == 0 {
            check(Design.restore(defaults) == settings.design, "lost edits at step \(step)")
        }
    }
    touch.clear()
    print("Passed 10,000 mixed actions with 200 persistence checks")
    let numbers: [CGFloat] = [
        .nan, .infinity, -.infinity, .greatestFiniteMagnitude, -.greatestFiniteMagnitude,
        .leastNonzeroMagnitude, -1, 0, 0.5, 120,
    ]
    for distance in numbers {
        for unit in numbers {
            let cells = Grid.dragCells(distance, unit: unit)
            if distance.isFinite && unit.isFinite && unit > 0 {
                check(cells.map { (-120...120).contains($0) } == true, "bounded drag")
            } else {
                check(cells == nil, "ignore nonfinite or collapsed stage")
            }
        }
    }
    let sample = try! Data(contentsOf: URL(fileURLWithPath: "Tests/Fixtures/interactive.json"))
    let layout = try! JSONEncoder().encode(settings.design)
    for iteration in 0..<4000 {
        autoreleasepool {
            let manifest = iteration.isMultiple(of: 2)
            var changed = manifest ? sample : layout
            for _ in 0...replay.index(5) {
                changed[replay.index(changed.count)] = UInt8(replay.index(256))
            }
            if iteration % 3 == 0 { changed = changed.prefix(replay.index(changed.count)) }
            if manifest {
                if let parsed = try? CustomWidget.decode(changed) {
                    check(CustomWidget.validID(parsed.id), "invalid manifest passed")
                }
            } else {
                defaults.set(changed, forKey: "design.v1")
                let restored = WidgetSettings(defaults: defaults)
                check(restored.design.valid, "invalid restore")
                if restored.recoveryNeeded {
                    check(
                        restored.design.tiles.isEmpty && defaults.data(forKey: "design.recovery") == changed,
                        "failed to quarantine corrupt layout")
                }
            }
        }
    }
    print("Passed 100 drag boundaries and 4,000 mutated layout and widget inputs")
    var pending = PendingRequests()
    let value = Reading("1", "Test")
    for _ in 0..<10000 {
        let batch = pending.begin([.reviews, .pulls])
        pending.invalidate(.pulls)
        let next = pending.begin([.pulls])
        let oldFirst = replay.index(2) == 0
        if !oldFirst { check(pending.finish(next, results: [.pulls: value]).count == 1, "new request") }
        check(
            pending.finish(batch, results: [.pulls: value, .reviews: value]) == [.reviews: value], "stale response"
        )
        if oldFirst { check(pending.finish(next, results: [.pulls: value]).count == 1, "late new request") }
        check(!pending.contains(.pulls) && !pending.contains(.reviews), "leaked request")
    }
    print("Passed 10,000 overlapping provider batches with out-of-order replies")
}

private func stressLibrary() throws {
    let fs = FileManager.default
    let root = fs.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    defer { try? fs.removeItem(at: root) }
    let library = WidgetLibrary(folder: root.appendingPathComponent("Widgets", isDirectory: true))
    try library.ensureFolder()
    let fixture = try String(contentsOfFile: "Examples/reading-goal.json", encoding: .utf8)
    let source = root.appendingPathComponent("input.json")
    func write(_ i: Int) throws {
        let variant = fixture.replacingOccurrences(of: "reading-goal", with: "stress-\(i)")
        try Data(variant.utf8).write(to: source, options: .atomic)
    }
    try write(0)
    let directory = open(library.folder.path, O_RDONLY | O_DIRECTORY)
    check(directory >= 0 && flock(directory, LOCK_EX | LOCK_NB) == 0, "lock fixture")
    check((try? library.install(source, replace: false)) == nil, "protect simultaneous installs")
    close(directory)
    for i in 0..<64 {
        try write(i)
        _ = try library.install(source, replace: false)
    }
    try write(64)
    check((try? library.install(source, replace: false)) == nil, "enforce library capacity")
    try write(1)
    _ = try library.install(source, replace: true)
    let fifo = library.folder.appendingPathComponent("stress-0.json")
    try fs.removeItem(at: fifo)
    check(mkfifo(fifo.path, 0o600) == 0, "create pipe fixture")
    let snapshot = library.scan()
    check(snapshot.widgets.count == 63 && snapshot.errors.count == 1, "isolate bad file without blocking")
    try fs.removeItem(at: fifo)
    try write(0)
    _ = try library.install(source, replace: false)
    check(library.scan().widgets.count == 64, "recover after failed file")
    print("Passed busy library, 64 installs, capacity, replacement, named pipe and recovery")
}

@MainActor func stressViews(settings: WidgetSettings, feed: Feed) async throws {
    let exits = PanelExit()
    let tile = Tile(kind: .clock)
    for cycle in 0..<100 {
        autoreleasepool {
            let panel = TilePanel(tile: tile, settings: settings, feed: feed)
            let rect = CGRect(x: -1920, y: 0, width: cycle.isMultiple(of: 2) ? 3840 : 800, height: 1080)
            panel.position(tile, screen: rect)
            check(rect.contains(panel.frame), "display bounds")
            exits.begin([panel], animated: cycle % 3 != 0)
            exits.finish()
            check(!panel.isVisible && panel.ignoresMouseEvents && panel.contentView == nil, "retire panel")
        }
        if cycle.isMultiple(of: 10) { await Task.yield() }
    }

    let sources = Set((0..<40).map { WebSource(name: "s\($0)", url: "https://example.com", refreshSeconds: 60) })
    let feeds = WebFeeds { _ in
        // A provider may ignore cancellation and return stale bytes anyway.
        try? await Task.sleep(for: .milliseconds(20))
        return Data("42".utf8)
    }
    for _ in 0..<50 {
        feeds.sync(sources)
        try await Task.sleep(for: .milliseconds(2))
        feeds.sync([])
    }
    try await Task.sleep(for: .milliseconds(100))
    check(feeds.readings.isEmpty, "canceled responses cannot revive hidden sources")
    feeds.sync(sources)
    for _ in 0..<100 {
        if feeds.readings.count == 40 { break }
        try await Task.sleep(for: .milliseconds(10))
    }
    check(feeds.readings.count == 40, "restore all sources")
    feeds.sync([])
    print("Passed 100 interrupted panel exits and 2,000 canceled pollers with 40 fresh readings")
}
