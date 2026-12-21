import AppKit

extension AppDelegate {
    @MainActor func profileWidgets() async throws {
        setbuf(stdout, nil)
        guard let screen = NSScreen.screens.first, !sessionLocked else { throw WidgetError("No unlocked display") }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let library = WidgetLibrary(folder: root)
        try library.ensureFolder()
        defer {
            try? FileManager.default.removeItem(at: root)
            UserDefaults.standard.removePersistentDomain(forName: testSuite)
        }
        let names = ["miso", "afterglow", "breeze", "swell", "pressing", "orbit"]
        for name in names {
            _ = try WebTools.pack(
                URL(fileURLWithPath: "Examples/" + name), to: root.appendingPathComponent(name + ".json"))
        }
        library.reload()
        let kinds = names.map(WidgetKind.custom) + [.year, .battery, .week, .clock]
        settings.edit { $0.tiles = Grid.arranged(kinds.map { Tile(kind: $0) }) }
        check(settings.design.shown.count == 10, "ten visible widgets")
        let start = ProcessInfo.processInfo.systemUptime
        for _ in 0..<200 { autoreleasepool { _ = library.reload() } }
        print("200 unchanged scans", ProcessInfo.processInfo.systemUptime - start)
        // Render the real panel views offline. Never attach to the lock screen.
        for tile in settings.design.shown {
            let panel = TilePanel(tile: tile, settings: settings, feed: feed)
            panels[tile.kind] = panel
            panel.ignoresMouseEvents = true
            panel.position(tile, screen: screen.frame)
            panel.orderFrontRegardless()
        }
        try await Task.sleep(for: .seconds(3))
        func browsers(_ view: NSView) -> [WidgetBrowser] {
            if let web = view as? WidgetBrowser { return [web] }
            return view.subviews.flatMap(browsers)
        }
        func verifyBrowsers() async throws {
            let pages = panels.values.compactMap(\.contentView).flatMap(browsers)
            check(pages.count == names.count, "one page per web widget")
            for page in pages {
                let rendered = try await page.evaluateJavaScript(
                    "Boolean(window.widgetReady && !window.widgetError)")
                check(rendered as? Bool == true, "animated page ready")
            }
        }
        try await verifyBrowsers()
        print("ready")
        try await Task.sleep(for: .seconds(9))
        dismissPanels()
        print("dismissed")
        try await Task.sleep(for: .seconds(10))
        check(panels.isEmpty, "all panels retired")
    }
}
