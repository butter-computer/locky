import WebKit

enum WebTools {
    static func package(_ directory: URL) throws -> (Data, CustomWidget) {
        func read(_ name: String) throws -> Data {
            try WidgetLibrary.readBytes(directory.appendingPathComponent(name))
        }
        guard var fields = try JSONSerialization.jsonObject(with: read("widget.json")) as? [String: Any],
            fields["type"] as? String == "web"
        else {
            throw WidgetError("Expected a web widget manifest in widget.json.")
        }
        for (key, name) in [("html", "index.html"), ("css", "style.css"), ("js", "widget.js")] {
            guard fields[key] == nil else { throw WidgetError("Move \(key) from widget.json to \(name).") }
            if key != "html"
                && !FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path)
            {
                continue
            }
            guard let text = String(data: try read(name), encoding: .utf8) else {
                throw WidgetError("Expected UTF-8 in \(name).")
            }
            fields[key] = text
        }
        let data = try JSONSerialization.data(
            withJSONObject: fields, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return (data, try CustomWidget.decode(data))
    }

    static func pack(_ directory: URL, to output: URL) throws -> String {
        let (data, widget) = try package(directory)
        try data.write(to: output, options: .withoutOverwriting)
        return "Packed \(widget.id) → \(output.path)"
    }

    @MainActor static func render(_ arguments: [String]) async throws {
        guard arguments.count >= 3 else { throw WidgetError(WidgetCommand.usage) }
        let (_, widget) = try WidgetLibrary.read(URL(fileURLWithPath: arguments[1]))
        guard widget.type == .web else { throw WidgetError("Render expects a version 2 web widget.") }
        var stacked = false
        var live = false
        var click: CGPoint?
        var flags = arguments.dropFirst(3)
        while let flag = flags.popFirst() {
            switch flag {
            case "--stacked": stacked = true
            case "--live": live = true
            case "--tap":
                guard let value = flags.popFirst() else { throw WidgetError("Supply x,y in 0…1 after --tap.") }
                let parts = value.split(separator: ",", omittingEmptySubsequences: false)
                guard parts.count == 2, let x = Double(parts[0]), let y = Double(parts[1]),
                    (0...1).contains(x), (0...1).contains(y)
                else { throw WidgetError("Expected --tap 0.5,0.5") }
                click = CGPoint(x: x, y: y)
            default: throw WidgetError("Unknown render option \(flag)")
            }
        }
        var readings: [WebSource: WebReading] = [:]
        if live {
            for source in widget.sources ?? [] {
                let data = try await WidgetHTTP.fetch(source)
                readings[source] = WebReading(data: data, updated: Date())
                print("Received \(source.name) (\(data.count) bytes)")
            }
        }
        let rect = CGRect(x: 0, y: 0, width: 384, height: stacked ? 324 : 164)
        let window = NSWindow(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
        let browser = WidgetBrowser()
        window.contentView = browser
        defer {
            browser.shutdown()
            window.contentView = nil
        }
        browser.present(widget, stacked: stacked, motion: true, interactive: true, readings: readings)
        for _ in 0..<120 {
            if browser.loaded,
                (try? await browser.evaluateJavaScript("Boolean(window.widgetReady)")) as? Bool == true
            {
                break
            }
            if let issue = browser.issue { throw WidgetError(issue) }
            try await Task.sleep(for: .milliseconds(50))
        }
        guard browser.loaded, try await browser.evaluateJavaScript("Boolean(window.widgetReady)") as? Bool == true
        else {
            throw WidgetError("Widget renderer did not become ready.")
        }
        if let click {
            browser.present(
                widget, stacked: stacked, motion: true, interactive: true, tap: WebTap(point: click),
                readings: readings)
        }
        try await Task.sleep(for: .milliseconds(450))
        if try await browser.evaluateJavaScript("Boolean(window.widgetError)") as? Bool == true {
            throw WidgetError("Widget script failed. Check the JavaScript and its data assumptions.")
        }
        let image = try await browser.takeSnapshot(configuration: nil)
        guard let tiff = image.tiffRepresentation,
            let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        else { throw WidgetError("PNG encoding failed.") }
        try png.write(to: URL(fileURLWithPath: arguments[2]), options: .withoutOverwriting)
        print("Rendered \(widget.id) → \(arguments[2])")
    }

    static func launchRender(_ args: [String]) -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        DispatchQueue.global().asyncAfter(deadline: .now() + 80) {
            FileHandle.standardError.write(Data("Renderer timeout\n".utf8))
            exit(1)
        }
        Task { @MainActor in
            do {
                try await render(args)
                exit(0)
            } catch {
                FileHandle.standardError.write(Data(("Locky — " + error.localizedDescription + "\n").utf8))
                exit(1)
            }
        }
        app.run()
        exit(1)
    }
}
