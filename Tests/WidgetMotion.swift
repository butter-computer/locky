import AppKit

extension AppDelegate {
    @MainActor func verifyWidgetMotion() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let library = WidgetLibrary(folder: root)
        try library.ensureFolder()
        defer {
            try? FileManager.default.removeItem(at: root)
            library.reload()
        }
        _ = try WebTools.pack(URL(fileURLWithPath: "Examples/miso"), to: root.appendingPathComponent("miso.json"))
        library.reload()
        let kind = WidgetKind.custom("miso")
        settings.edit { $0.tiles = [Tile(kind: kind, stacked: true)] }
        settings.selected = kind
        settings.motion = true
        let enabled = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        func browsers(_ view: NSView) -> [WidgetBrowser] {
            if let browser = view as? WidgetBrowser { return [browser] }
            return view.subviews.flatMap(browsers)
        }

        func ready(_ view: NSView, count: Int) async throws -> [WidgetBrowser] {
            for _ in 0..<80 {
                let views = browsers(view)
                if views.count == count && views.allSatisfy({ $0.loaded }) {
                    try await Task.sleep(for: .milliseconds(250))
                    return views
                }
                try await Task.sleep(for: .milliseconds(50))
            }
            throw WidgetError("Missing animated widget in preview")
        }

        // Compare only the cat area. A clock tick or a star cannot satisfy this check.
        func framesChange(_ views: [WidgetBrowser], expected: Bool, label: String) async throws {
            func frame(_ view: WidgetBrowser) async throws -> Data {
                let image = try await view.takeSnapshot(configuration: nil)
                guard let bitmap = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                    throw WidgetError("No animation snapshot")
                }
                let w = CGFloat(bitmap.width)
                let h = CGFloat(bitmap.height)
                let rect = CGRect(x: w * 0.29, y: h * 0.53, width: w * 0.54, height: h * 0.4)
                guard let cat = bitmap.cropping(to: rect),
                    let pixels = NSBitmapImageRep(cgImage: cat).representation(using: .png, properties: [:])
                else { throw WidgetError("Missing cat pixels") }
                return pixels
            }
            var samples = Array(repeating: Set<Data>(), count: views.count)
            for _ in 0..<4 {
                try await Task.sleep(for: .milliseconds(170))
                for (i, view) in views.enumerated() { samples[i].insert(try await frame(view)) }
            }
            print(label, samples.map(\.count))
            check(samples.allSatisfy { expected ? $0.count > 1 : $0.count == 1 }, label)
        }

        openEditor()
        guard let canvas = editor?.contentView else { throw WidgetError("Missing editor") }
        let views = try await ready(canvas, count: 2)
        try await framesChange(views, expected: enabled, label: "Miso canvas and inspector frames")
        settings.motion = false
        try await Task.sleep(for: .milliseconds(300))
        try await framesChange(views, expected: false, label: "Paused canvas and inspector frames")
        settings.motion = true
        editor?.close()
        togglePreview()
        guard let host = panels[kind]?.contentView else { throw WidgetError("No Miso panel") }
        let panel = try await ready(host, count: 1)
        try await framesChange(panel, expected: enabled, label: "Miso live panel frames")
        displaySlept()
        try await Task.sleep(for: .milliseconds(300))
        try await framesChange(panel, expected: false, label: "Miso paused during simulated display sleep")
        syncSession()
        try await Task.sleep(for: .milliseconds(300))
        try await framesChange(panel, expected: enabled, label: "Miso resumed after simulated wake")
        endPreview()
    }
}
