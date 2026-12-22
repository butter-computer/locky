import SwiftUI

func checkLayout() {
    do {
        try checkUpdates()
        try checkCustomWidgets()
        try checkWebWidgets()
    } catch { check(false, "Update or widget checks failed — \(error)") }
    checkRecovery()
    checkProviders()
    let desktop = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/wallpaper.jpg")
    let previous = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
        "Info.plist")
    let bookmark = try! previous.bookmarkData(
        options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
    check(Feed.currentImage(desktop, bookmark: nil) == desktop, "automatic Downloads image")
    check(Feed.currentImage(desktop, bookmark: bookmark) == desktop, "ignore outdated manual selection")
    check(Feed.currentImage(nil, bookmark: bookmark) == nil, "no stale image when unavailable")

    let suite = "com.buttercomputer.Witty.Model." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    prefs.set(false, forKey: "showWallpaper")
    WidgetSettings.migrate(
        ["enabledWidgets": ["year", "battery"], "showWallpaper": true, "unrelated": true], to: prefs)
    WidgetSettings.migrate(["design.v1": Data()], to: prefs)
    check(
        !prefs.bool(forKey: "showWallpaper") && prefs.object(forKey: "unrelated") == nil
            && prefs.data(forKey: "design.v1") == nil, "selective one-time migration")
    let s = WidgetSettings(defaults: prefs)
    check(s.fadeOnUnlock && s.motion, "fade enabled by default")
    s.fadeOnUnlock = false
    let noFade = WidgetSettings(defaults: prefs)
    check(!noFade.fadeOnUnlock && noFade.motion, "instant unlock independent of motion")
    check(Theme(rawValue: "Glass") == .glass, "preserve existing Glass layouts")
    #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            check(Theme.glass.title == "Liquid Glass", "native glass theme available")
        }
    #endif
    check(s.design.shown.map(\.kind) == [.battery, .year], "migration")
    for k in WidgetKind.allCases where s.design.tile(k) == nil { s.pin(k) }
    check(s.design.tiles.count == 10, "pin cap")
    for i in 0..<200 {
        let index = i % 10
        var t = s.design.tiles[index]
        t.x = i * 41 % 158 - 12
        t.y = i * 53 % 100 - 5
        t.width = 9 + i % 20
        t.stacked = i % 3 == 1
        t.theme = Theme.allCases[i % Theme.allCases.count]
        s.update(t)
        check(s.design.tiles.allSatisfy { Grid.valid($0, among: s.design.tiles) }, "collision or bounds")
    }
    s.edit {
        $0.tint = .wallpaper
        $0.zone = .ny
        $0.theme = .paper
        $0.note = "Test"
    }
    s.showWallpaper = true
    s.clicks = false
    s.motion = false
    let restored = WidgetSettings(defaults: prefs)
    check(restored.showWallpaper && !restored.motion && !restored.clicks, "interaction preferences")
    s.clicks = true
    let model = s.design
    check(Design.load(prefs) == model, "restore design")
    s.arrange()
    check(s.design.tiles.allSatisfy { Grid.valid($0, among: s.design.tiles) }, "arrange")
    s.undo()
    check(s.design == model, "undo")
    for t in s.design.tiles { s.pin(t.kind) }
    check(Design.load(prefs).tiles.isEmpty, "empty selection")
    for kind in WidgetKind.allCases {
        s.pin(kind)
        check(s.design.shown.first?.kind == kind, "pin")
        let touch = TouchState()
        let tile = s.design.tiles[0]
        touch.click(tile, settings: s)
        check(kind == .focus ? s.design.focusEnd != nil : touch.flipped, "first click " + kind.title)
        touch.click(tile, settings: s)
        check(!touch.flipped && s.design.focusEnd == nil, "second click")
        let d = s.design
        let reading = Reading.read(kind, at: Date(), design: d, data: [:])
        let alt = reading.detail(for: kind, at: Date(), design: d)
        check(!alt.caption.isEmpty && !alt.value.isEmpty, "detail face")
        s.toggle(kind)
        check(s.design.shown.isEmpty && s.design.tile(kind) != nil, "hide")
        s.toggle(kind)
        s.pin(kind)
    }
    let now = Date()
    check(
        Reading.read(
            .focus, at: now, design: Design(tiles: [], focusEnd: now.addingTimeInterval(1200)), data: [:]
        ).value == "20:00", "focus")
    check(
        Reading.read(.countdown, at: Date(), design: Design(tiles: [], target: Date()), data: [:]).value
            == "Today", "countdown")
    let detail = Reading("80", "Contributions", dots: Array(1...9)).detail(
        for: .contributions, at: Date(), design: model)
    check(detail.value == "42", "seven day total")
    print(
        "Model passed: 34 pin/toggle cycles, migration, 10-pin limit, 200 grid edits, undo, empty and saved layouts"
    )
}

struct StyleSheet: View {
    let values: [WidgetKind: Reading]
    private let kinds: [WidgetKind] = [.battery, .weather, .week, .year, .clock, .storage, .focus, .day]
    var body: some View {
        let design = Design(tiles: [])
        VStack(spacing: 24) {
            ForEach([0, 4], id: \.self) { start in
                HStack(spacing: 20) {
                    ForEach(start..<(start + 4), id: \.self) { i in
                        let k = kinds[i]
                        let theme = Theme.allCases[i]
                        VStack(spacing: 8) {
                            WidgetFace(
                                tile: Tile(kind: k, theme: theme), design: design,
                                reading: Reading.read(k, at: Date(), design: design, data: values), date: Date(),
                                wallpaper: .cyan
                            ).frame(width: 192, height: 82)
                            Text(theme.title).foregroundStyle(.white.opacity(0.78)).font(
                                .system(size: 13, weight: .medium))
                        }
                    }
                }
            }
        }.padding(28).background(
            LinearGradient(
                colors: [Color(hex: 0x323842), Color(hex: 0x172329), Color(hex: 0x372b39)],
                startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}

extension AppDelegate {
    func testProviders() {
        Task { @MainActor in
            let github = await Task.detached { Providers.github([.contributions, .pulls, .reviews, .inbox]) }.value
            check(
                github.count == 4 && github.values.allSatisfy { $0.value != "Offline" }
                    && (github[.contributions]?.dots.count ?? 0) >= 57, "GitHub counts and calendar")
            check(github[.pulls]?.extra != nil && github[.reviews]?.extra != nil, "GitHub detail counts")
            let weather = await Providers.weather(.london)
            check(weather.value.contains("°C"), "weather")
            for kind in [WidgetKind.docker, .tailscale, .warp, .ollama] {
                let r = await Providers.service(kind)
                print(kind, r.value)
            }
            for k in WidgetKind.allCases {
                check(
                    NSImage(systemSymbolName: k.symbol, accessibilityDescription: nil) != nil,
                    "symbol " + k.rawValue)
                if k.section == .apps && k.applicationURL == nil { print("Optional app unavailable:", k.title) }
            }
            var d = Design(tiles: [Tile(kind: .music)])
            feed.refresh(d)
            feed.track(
                Notification(
                    name: .init("com.spotify.client.PlaybackStateChanged"),
                    userInfo: ["Name": "Test song", "Player State": "Playing"]))
            check(feed.values[.music]?.value == "Test song", "music callback")
            d.tiles = []
            feed.refresh(d)
            check(feed.values[.music]?.value == "Idle", "stop retaining music on hide")
            check(feed.values[.codex] == nil && feed.values[.linear] == nil, "skip unrequested apps")
            d.tiles = Grid.arranged([Tile(kind: .codex), Tile(kind: .linear)])
            feed.refresh(d)
            check(feed.values[.codex] != nil && feed.values[.linear] != nil, "app session data")
            print("Provider checks passed")
            exit(0)
        }
    }
}

extension AppDelegate {
    func testOffscreen() {
        setbuf(stdout, nil)
        checkLayout()
        settings.showWallpaper = true
        feed.refreshWallpaper()
        feed.refresh(settings.design)
        settings.edit {
            $0.tiles[0].x = 9
            $0.tiles[0].y = 43
            $0.tiles[0].stacked = true
            $0.tiles[0].width = 21
            $0.tint = .wallpaper
            $0.theme = .glow
        }
        settings.selected = .battery
        let view = NSHostingView(
            rootView: Editor(settings: settings, feed: feed, screen: CGSize(width: 1512, height: 982), done: {}))
        view.sizingOptions = []
        view.frame.size = CGSize(width: 1230, height: 740)
        let win = NSWindow(contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        win.contentView = view
        win.appearance = NSAppearance(named: .darkAqua)
        after(1.8) { [self] in
            check(!win.isVisible, "offscreen only")
            snapshot(view, "Layout")
            settings.selected = nil
            view.frame.size = CGSize(width: 950, height: 580)
            view.layoutSubtreeIfNeeded()
            snapshot(view, "Compact")
            check(view.bounds.size == CGSize(width: 950, height: 580), "minimum editor size")
            let sample = URL(fileURLWithPath: ".build/Layout.png")
            let art = Wallpaper.load(sample)
            check(art.image != nil && art.color != Wallpaper().color, "color extraction")
            feed.refreshWallpaper(force: true)
            after(0.8) { [self] in
                let desktop = NSWorkspace.shared.desktopImageURL(for: NSScreen.screens.first!)
                check(feed.lastArt == desktop, "automatic current wallpaper")
                if let desktop, let image = Wallpaper.load(desktop).image {
                    check(feed.wallpaper.image?.size == image.size, "loaded desktop image")
                }
                let style = NSHostingView(rootView: StyleSheet(values: feed.values))
                style.frame.size = style.fittingSize
                snapshot(style, "Styles")
                let menu = NSHostingView(
                    rootView: Manager(
                        settings: settings, feed: feed, preview: {}, edit: {}, quit: {}, checkUpdates: {},
                        pasteboard: promptBoard))
                menu.frame.size = menu.fittingSize
                snapshot(menu, "Pinned")
                check(
                    AgentPrompt.copy(to: promptBoard) && promptBoard.string(forType: .string) == AgentPrompt.text,
                    "copy agent instructions on isolated pasteboard")
                promptBoard.releaseGlobally()
                let library = WidgetLibrary(folder: URL(fileURLWithPath: "Examples", isDirectory: true))
                library.reload()
                let sampleKind = WidgetKind.custom("reading-goal")
                settings.pin(sampleKind)
                let catalog = NSHostingView(
                    rootView: Catalog(settings: settings, initialCategory: .section(.custom))
                        .frame(width: 316, height: 440).padding(16).environment(\.colorScheme, .dark))
                catalog.frame.size = catalog.fittingSize
                snapshot(catalog, "CustomCatalog")
                let preview = NSHostingView(
                    rootView: WidgetFace(
                        tile: settings.design.tile(sampleKind)!, design: settings.design,
                        reading: Reading.read(sampleKind, at: Date(), design: settings.design, data: [:]),
                        date: Date(), wallpaper: .mint
                    ).frame(width: 192, height: 82))
                preview.frame.size = preview.fittingSize
                snapshot(preview, "CustomWidget")
                print("Agent clipboard and custom widget previews passed")
                check(!win.isVisible && panels.isEmpty, "no visible test windows")
                print("Offscreen editor, automatic wallpaper, stale selection and tint extraction passed")
                Task { @MainActor in
                    // Use real panel layers without ever showing windows or attaching to a lock space.
                    let outgoing = self.settings.design.shown.map { tile in
                        let panel = TilePanel(tile: tile, settings: self.settings, feed: self.feed)
                        panel.position(tile, screen: CGRect(x: 0, y: 0, width: 1512, height: 982))
                        panel.contentView?.layoutSubtreeIfNeeded()
                        return panel
                    }
                    for panel in outgoing { self.panels[panel.kind] = panel }
                    self.locked = true
                    self.didUnlock()
                    self.refresh()
                    check(self.panels.isEmpty, "unlock retires panels before display refresh")
                    do {
                        try await self.verifyFade(outgoing)
                        try await verifyWebRecovery()
                        try await verifyFeedUpdates()
                        try await stressViews(settings: self.settings, feed: self.feed)
                    } catch {
                        check(false, "Offscreen integration failed — \(error)")
                    }
                    UserDefaults.standard.removePersistentDomain(forName: self.testSuite)
                    exit(0)
                }
            }
        }
    }
}
