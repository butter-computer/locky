import AppKit

enum WidgetStarters {
    static let names = ["Breeze", "Afterglow", "Miso", "Orbit", "Pressing", "Swell"]

    static func folder(_ name: String) -> URL? {
        #if TESTS
            return URL(fileURLWithPath: "Examples", isDirectory: true).appendingPathComponent(name.lowercased())
        #else
            return Bundle.main.url(forResource: name, withExtension: nil)
        #endif
    }

    // Compare decoded content once per starter, so JSON formatting and key order don't affect the filter.
    private static let originals: [String: CustomWidget] = {
        var widgets: [String: CustomWidget] = [:]
        for name in names {
            guard let url = folder(name), let (_, widget) = try? WebTools.package(url) else { continue }
            widgets[widget.id] = widget
        }
        return widgets
    }()

    static func isOriginal(_ widget: CustomWidget) -> Bool {
        originals[widget.id] == widget
    }
}

struct WidgetLibrary {
    static let user = WidgetLibrary(
        folder: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Locky/Widgets", isDirectory: true))
    static let changed = Notification.Name("com.buttercomputer.Locky.widgetsChanged")
    let folder: URL

    struct Snapshot: Equatable {
        var widgets: [String: CustomWidget] = [:]
        var errors: [String] = []
    }
    // Only the app's main thread publishes a new catalog. Persisted pins store an ID, never file contents.
    private(set) static var current = Snapshot()

    func ensureFolder() throws {
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        guard try folder.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
            throw WidgetError("The widgets directory must not be a symbolic link.")
        }
    }

    static func read(_ url: URL) throws -> (Data, CustomWidget) {
        let data = try readBytes(url)
        return (data, try CustomWidget.decode(data))
    }

    static func readBytes(_ url: URL) throws -> Data {
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else {
            throw WidgetError("Cannot open widget file. Check file access and avoid symbolic links.")
        }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size <= CustomWidget.maxSize else {
            throw WidgetError("Use a regular file of at most 256 KiB.")
        }
        return try file.read(upToCount: CustomWidget.maxSize + 1) ?? Data()
    }

    func scan() -> Snapshot {
        var next = Snapshot()
        guard FileManager.default.fileExists(atPath: folder.path) else { return next }
        do {
            try ensureFolder()
            let files = try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
            )
            .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            if files.count > 64 { next.errors.append("Only the first 64 widget files are loaded.") }
            for url in files.prefix(64) {
                do {
                    let (_, widget) = try Self.read(url)
                    guard url.lastPathComponent == widget.id + ".json" else {
                        throw WidgetError("File name must be \(widget.id).json.")
                    }
                    next.widgets[widget.id] = widget
                } catch { next.errors.append("\(url.lastPathComponent) — \(error.localizedDescription)") }
            }
        } catch { next.errors.append(error.localizedDescription) }
        return next
    }

    @discardableResult func reload() -> Bool {
        let next = scan()
        guard Self.current != next else { return false }
        Self.current = next
        return true
    }

    func install(_ source: URL, replace: Bool) throws -> CustomWidget {
        let (data, widget) = try Self.read(source)
        try ensureFolder()
        let destination = folder.appendingPathComponent(widget.id + ".json")
        let existing = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        ).filter { $0.pathExtension == "json" }
        var info = stat()
        let exists = lstat(destination.path, &info) == 0
        if exists {
            guard replace else {
                throw WidgetError("ID already installed. Choose another ID or explicitly update with --replace.")
            }
            guard info.st_mode & S_IFMT == S_IFREG else {
                throw WidgetError("Refusing to replace a non-regular file.")
            }
        } else if existing.count >= 64 {
            throw WidgetError("The widget library is full (64 files).")
        }
        // Publish a complete file in one operation. Exclusive creation also protects concurrent installs.
        let temp = folder.appendingPathComponent("." + UUID().uuidString)
        try data.write(to: temp, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: temp) }
        guard renamex_np(temp.path, destination.path, exists ? 0 : UInt32(RENAME_EXCL)) == 0 else {
            throw WidgetError("Could not install \(widget.id). Check folder permissions and ID collisions.")
        }
        return widget
    }
}
