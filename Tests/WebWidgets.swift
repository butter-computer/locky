import AppKit

func checkWebWidgets() throws {
    let fs = FileManager.default
    let dir = fs.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let library = WidgetLibrary(folder: dir.appendingPathComponent("Widgets"))
    let suite = "com.buttercomputer.Witty.Web." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer {
        try? fs.removeItem(at: dir)
        library.reload()
        prefs.removePersistentDomain(forName: suite)
    }
    try fs.createDirectory(at: dir, withIntermediateDirectories: true)
    let file = dir.appendingPathComponent("breeze.json")
    let pack = ["pack", "Examples/breeze", file.path]
    _ = try WidgetCommand.execute(pack, library: library)
    check((try? WidgetCommand.execute(pack, library: library)) == nil, "never overwrite packed widgets")
    let (data, widget) = try WidgetLibrary.read(file)
    check(
        widget.type == .web && widget.js?.contains("witty:update") == true
            && widget.css?.contains("@keyframes") == true, "pack code")
    let source = widget.sources!.first!
    check(source.name == "weather" && source.refreshSeconds == 1200, "source configuration")
    var fields = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    func rejects(_ key: String, _ value: Any) -> Bool {
        var invalid = fields
        invalid[key] = value
        let bytes = try! JSONSerialization.data(withJSONObject: invalid)
        return (try? CustomWidget.decode(bytes)) == nil
    }
    check(
        rejects("version", 1) && rejects("html", " ") && rejects("html", String(repeating: "x", count: 262145))
            && rejects("detail", "oops"), "web manifest limits")
    let sources = fields["sources"] as! [[String: Any]]
    check(rejects("sources", sources + sources), "duplicate sources")
    for (key, value) in [
        ("name", "Bad" as Any), ("headers", ["Authorization": "denied"]), ("refreshSeconds", 29),
        ("refreshSeconds", 86401),
        ("url", "http://example.com"), ("url", "https://127.0.0.1"), ("url", "https://[::1]"),
        ("url", "https://host.local"),
        ("url", "https://username@example.com"), ("url", "https://example.com:1234"), ("url", "file:///tmp/file"),
    ] {
        var invalid = sources
        invalid[0][key] = value
        check(rejects("sources", invalid), "reject unsafe source \(key)=\(value)")
    }
    fields["sources"] = nil
    _ = try CustomWidget.decode(JSONSerialization.data(withJSONObject: fields))
    _ = try library.install(file, replace: false)
    library.reload()
    let kind = WidgetKind.custom("breeze")
    let settings = WidgetSettings(defaults: prefs)
    check(kind.webWidget == widget && settings.design.tile(kind) == nil, "web catalog")
    settings.pin(kind)
    let tile = settings.design.tile(kind)!
    let touch = TouchState()
    let point = CGPoint(x: 0.34, y: 0.9)
    touch.click(tile, settings: settings, point: point)
    check(!touch.flipped && touch.webTap?.point == point, "web targets")
    touch.clear()
    settings.clicks = false
    touch.click(tile, settings: settings)
    check(touch.webTap == nil, "disabled web clicks")
    settings.clicks = true
    settings.toggle(kind)
    touch.click(tile, settings: settings)
    check(touch.webTap == nil, "hidden web clicks")
    var reading = WebReading()
    check(reading.payload["status"] as? String == "loading", "initial state")
    reading.failed = true
    check(reading.payload["status"] as? String == "error", "offline state")
    reading = WebReading(data: Data("[4]".utf8), updated: Date(timeIntervalSince1970: 9))
    check(reading.payload["status"] as? String == "ready", "live data")
    reading.failed = true
    let stale = reading.payload
    check(
        stale["status"] as? String == "stale" && stale["updatedAt"] as? Double == 9000
            && stale["data"] as? [Int] == [4], "stale data")
    print("Web widgets passed: packaging, sources, validation, installation, taps and offline states")
}

extension AppDelegate {
    @MainActor func verifyWebPanel() async throws {
        let library = WidgetLibrary(folder: URL(fileURLWithPath: "Tests/Fixtures", isDirectory: true))
        library.reload()
        let kind = WidgetKind.custom("interactive")
        settings.pin(kind)
        togglePreview()
        guard let panel = panels[kind], let host = panel.contentView else { throw WidgetError("No web panel") }
        func findBrowser(_ view: NSView) -> WidgetBrowser? {
            if let browser = view as? WidgetBrowser { return browser }
            for child in view.subviews {
                if let browser = findBrowser(child) { return browser }
            }
            return nil
        }
        for _ in 0..<100 {
            if let browser = findBrowser(host), browser.loaded,
                (try? await browser.evaluateJavaScript("Boolean(window.widgetReady)")) as? Bool == true
            {
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        guard let browser = findBrowser(host), browser.loaded else { throw WidgetError("Web panel did not load") }
        func color(_ browser: WidgetBrowser) async throws -> NSColor {
            let image = try await browser.takeSnapshot(configuration: nil)
            let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
            return bitmap.colorAt(x: bitmap.pixelsWide / 3, y: bitmap.pixelsHigh / 3)!.usingColorSpace(.sRGB)!
        }
        let before = try await color(browser)
        check(before.redComponent > 0.9 && before.greenComponent < 0.32, "wide web layout")
        mouse(host, host.bounds.width * 0.75, host.bounds.height * 0.75)
        try await Task.sleep(for: .milliseconds(400))
        let afterTap = try await color(browser)
        check(
            afterTap.greenComponent > 0.9 && afterTap.redComponent < 0.32,
            "web panel delivered click to lower right")
        settings.fadeOnUnlock = false
        endPreview()
        check(panels.isEmpty && panel.contentView == nil && !panel.isVisible, "immediate web preview dismissal")
        settings.fadeOnUnlock = true
        settings.selected = nil
        openEditor()
        guard let editorView = editor?.contentView else { throw WidgetError("Missing editor") }
        try await Task.sleep(for: .milliseconds(500))
        guard let canvas = findBrowser(editorView) else { throw WidgetError("Missing canvas preview") }
        mouse(canvas, canvas.bounds.midX, canvas.bounds.midY)
        try await Task.sleep(for: .milliseconds(350))
        check(settings.selected == kind, "select custom widget to edit layout")
        settings.selected = nil
        try await Task.sleep(for: .milliseconds(250))
        mouse(editorView, 1088, 28)
        var interactive: WidgetBrowser?
        for _ in 0..<60 {
            try await Task.sleep(for: .milliseconds(50))
            if let page = findBrowser(editorView), page.loaded,
                (try? await page.evaluateJavaScript("Boolean(window.widgetReady && latest.state.interactive)"))
                    as? Bool == true
            {
                interactive = page
                break
            }
        }
        guard let live = interactive else { throw WidgetError("Missing interactive canvas") }
        mouse(live, live.bounds.width * 0.75, live.bounds.height * 0.75)
        try await Task.sleep(for: .milliseconds(400))
        let editorPixel = try await color(live)
        check(editorPixel.greenComponent > 0.9 && editorPixel.redComponent < 0.32, "editor web click target")
        editor?.close()
        print("Web preview passed: rendered pixels, targeted panel click, edit selection and Try clicks")
    }
}

private actor FixtureAPI {
    private(set) var count = 0
    func next() throws -> Data {
        count += 1
        if count > 1 { throw WidgetError("Offline") }
        return Data("42".utf8)
    }
}

@MainActor func verifyFeedUpdates() async throws {
    let api = FixtureAPI()
    let source = WebSource(name: "fixture", url: "https://example.com/api", refreshSeconds: 3600)
    let feeds = WebFeeds { _ in try await api.next() }
    feeds.sync([source])
    feeds.sync([source])
    for _ in 0..<100 {
        if feeds.readings[source] != nil { break }
        try await Task.sleep(for: .milliseconds(10))
    }
    let count = await api.count
    check(count == 1 && feeds.readings[source]?.payload["data"] as? Int == 42, "single poller")
    feeds.sync([source], force: true)
    for _ in 0..<100 {
        if feeds.readings[source]?.failed == true { break }
        try await Task.sleep(for: .milliseconds(10))
    }
    check(feeds.readings[source]?.payload["status"] as? String == "stale", "retain data on refresh failure")
    feeds.sync([source], force: true)
    feeds.sync([])
    try await Task.sleep(for: .milliseconds(50))
    check(feeds.readings.isEmpty, "hidden widgets stop polling and drop readings")
}

@MainActor func verifyWebRecovery() async throws {
    let (data, widget) = try WidgetLibrary.read(URL(fileURLWithPath: "Tests/Fixtures/interactive.json"))
    let browser = WidgetBrowser()
    let window = NSWindow(
        contentRect: CGRect(x: 0, y: 0, width: 384, height: 164),
        styleMask: [.borderless], backing: .buffered, defer: false)
    window.contentView = browser
    defer {
        browser.shutdown()
        window.contentView = nil
    }
    func waitForState() async throws {
        for _ in 0..<120 {
            if browser.loaded,
                (try? await browser.evaluateJavaScript("Boolean(window.widgetReady)")) as? Bool == true
            {
                return
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw WidgetError("Lost web state after reload")
    }
    browser.present(widget, stacked: false, motion: true, interactive: true, readings: [:])
    try await waitForState()
    for _ in 0..<2 {
        browser.webViewWebContentProcessDidTerminate(browser)
        check(!browser.loaded, "stop delivery to failed renderer")
        browser.present(
            widget, stacked: true, motion: false, interactive: true,
            tap: WebTap(point: CGPoint(x: 0.5, y: 0.5)), readings: [:])
        try await waitForState()
        let correct = try await browser.evaluateJavaScript(
            "latest.state.stacked && !latest.state.motion && latest.tap === null")
        check(correct as? Bool == true, "reload latest state without replaying taps")
    }
    browser.webViewWebContentProcessDidTerminate(browser)
    check(browser.issue == "Widget stopped", "bound repeated failures")
    var fields = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    fields["id"] = "replacement"
    fields["sources"] = [["name": "demo", "url": "https://example.com/feed", "refreshSeconds": 120]]
    let replacement = try CustomWidget.decode(JSONSerialization.data(withJSONObject: fields))
    browser.present(replacement, stacked: false, motion: false, interactive: false, readings: [:])
    try await waitForState()
    let source = replacement.sources!.first!
    let readings = [source: WebReading(data: Data("[17]".utf8), updated: Date())]
    browser.present(replacement, stacked: false, motion: true, interactive: true, readings: readings)
    for _ in 0..<1000 {
        browser.present(replacement, stacked: false, motion: true, interactive: true, readings: readings)
    }
    browser.present(
        replacement, stacked: false, motion: true, interactive: true, hovered: true, readings: readings)
    let kept = try await browser.evaluateJavaScript(
        "latest.state.hovered && latest.state.sources.demo.data[0] === 17")
    check(kept as? Bool == true, "retain sources on hover")
    browser.present(replacement, stacked: false, motion: true, interactive: true, hovered: true, readings: [:])
    let cleared = try await browser.evaluateJavaScript(
        "latest.state.sources.demo.status === 'loading' && !latest.state.sources.demo.data")
    check(cleared as? Bool == true, "drop expired payload")
    browser.webViewWebContentProcessDidTerminate(browser)
    browser.shutdown()
    try await Task.sleep(for: .milliseconds(550))
    check(!browser.loaded && !browser.isLoading, "shutdown cancels retry")
    print("Web recovery passed. Restored state twice, bounded crashes, replaced widget and canceled reload.")
}
