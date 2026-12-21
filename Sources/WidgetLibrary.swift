import AppKit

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

    // Only cache successful decodes. Check the opened descriptor on every scan
    // so a deleted, unreadable or replaced file never keeps its previous face.
    private struct Revision: Equatable {
        let device: dev_t
        let inode: ino_t
        let bytes: off_t
        let modified: timespec
        let changed: timespec

        init(_ file: stat) {
            device = file.st_dev
            inode = file.st_ino
            bytes = file.st_size
            modified = file.st_mtimespec
            changed = file.st_ctimespec
        }

        static func == (a: Self, b: Self) -> Bool {
            a.device == b.device && a.inode == b.inode && a.bytes == b.bytes
                && a.modified.tv_sec == b.modified.tv_sec && a.modified.tv_nsec == b.modified.tv_nsec
                && a.changed.tv_sec == b.changed.tv_sec && a.changed.tv_nsec == b.changed.tv_nsec
        }
    }
    private static var revisions: [URL: Revision] = [:]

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
        try withFile(url) { file, _ in try bytes(file) }
    }

    private static func bytes(_ file: FileHandle) throws -> Data {
        try file.read(upToCount: CustomWidget.maxSize + 1) ?? Data()
    }

    private static func withFile<T>(_ url: URL, read: (FileHandle, Revision) throws -> T) throws -> T {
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
        return try read(file, Revision(info))
    }

    func scan() -> Snapshot {
        var revisions: [URL: Revision] = [:]
        return scan(revisions: &revisions, reuse: false)
    }

    private func scan(revisions: inout [URL: Revision], reuse: Bool) -> Snapshot {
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
                    try Self.withFile(url) { file, revision in
                        let id = url.deletingPathExtension().lastPathComponent
                        if reuse, Self.revisions[url] == revision, let widget = Self.current.widgets[id] {
                            next.widgets[id] = widget
                        } else {
                            let widget = try CustomWidget.decode(Self.bytes(file))
                            guard url.lastPathComponent == widget.id + ".json" else {
                                throw WidgetError("File name must be \(widget.id).json.")
                            }
                            next.widgets[widget.id] = widget
                        }
                        revisions[url] = revision
                    }
                } catch { next.errors.append("\(url.lastPathComponent) — \(error.localizedDescription)") }
            }
        } catch { next.errors.append(error.localizedDescription) }
        return next
    }

    @discardableResult func reload() -> Bool {
        var revisions: [URL: Revision] = [:]
        let next = scan(revisions: &revisions, reuse: true)
        Self.revisions = revisions
        guard Self.current != next else { return false }
        Self.current = next
        return true
    }

    func install(_ source: URL, replace: Bool) throws -> String {
        let (data, widget) = try Self.read(source)
        try ensureFolder()
        // Serialize the capacity check and rename across simultaneous CLI installs.
        let directory = open(folder.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard directory >= 0 else { throw WidgetError("Cannot open the widgets directory.") }
        defer { close(directory) }
        guard flock(directory, LOCK_EX | LOCK_NB) == 0 else {
            throw WidgetError("Widget library busy. Retry the installation.")
        }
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
        return widget.id
    }
}
