import Foundation

// Import only from the previous app explicitly selected by the installer.
// Keep the source intact so an interrupted installation can be retried.
enum Upgrade {
    static func run(from name: String) throws {
        guard name.range(of: #"\A[A-Za-z][A-Za-z0-9]{0,39}\z"#, options: .regularExpression) != nil,
            name.lowercased() != "witty"
        else { throw WidgetError("Invalid previous app name.") }
        let previous = UserDefaults.standard.persistentDomain(forName: "com.buttercomputer." + name) ?? [:]
        let root = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support").appendingPathComponent(name)
        let source = root.appendingPathComponent("Widgets")
        if FileManager.default.fileExists(atPath: source.path) {
            for directory in [root, source] {
                guard try directory.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
                    throw WidgetError("Cannot import a linked widget folder.")
                }
            }
            try copyWidgets(from: source, name: name, to: .user)
        }
        WidgetSettings.migrate(previous, to: .standard)
        guard UserDefaults.standard.synchronize() else { throw WidgetError("Could not save Witty preferences.") }
    }

    static func copyWidgets(from folder: URL, name: String, to library: WidgetLibrary) throws {
        let files = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        ).filter { $0.pathExtension == "json" }
        guard files.count <= 64 else { throw WidgetError("The previous widget folder exceeds 64 widgets.") }
        for file in files {
            let (data, widget) = try WidgetLibrary.read(file)
            guard file.lastPathComponent == widget.id + ".json" else {
                throw WidgetError("Widget filename does not match its ID.")
            }
            var updated = data
            if let js = widget.js, var fields = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                // Limit changes to the JavaScript bridge and event name. Preserve user text and feed URLs.
                fields["js"] = js.replacingOccurrences(
                    of: #"\b"# + NSRegularExpression.escapedPattern(for: name) + #"\b"#,
                    with: "Witty", options: .regularExpression
                ).replacingOccurrences(of: name.lowercased() + ":update", with: "witty:update")
                updated = try JSONSerialization.data(
                    withJSONObject: fields, options: [.sortedKeys, .withoutEscapingSlashes])
            }
            let destination = library.folder.appendingPathComponent(file.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                guard try WidgetLibrary.read(destination).1 == CustomWidget.decode(updated) else {
                    throw WidgetError("A different widget already uses the ID \(widget.id).")
                }
                continue
            }
            let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try updated.write(to: temp, options: .withoutOverwriting)
            defer { try? FileManager.default.removeItem(at: temp) }
            _ = try library.install(temp, replace: false)
        }
    }
}
