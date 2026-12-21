import AppKit

enum WidgetCommand {
    static let usage = """
        Witty custom widgets
          widgets guide                    Read the format and examples
          widgets init DIR [NAME]          Copy Breeze or a named starter into a new folder
          widgets pack DIR FILE            Bundle widget.json, index.html, style.css and widget.js
          widgets render FILE PNG [--stacked] [--tap 0.5,0.5] [--live]
          widgets list                     List installed widgets and validation errors
          widgets validate FILE            Check a JSON widget without installing
          widgets install FILE [--replace] Add or explicitly update a widget
        """
    static var guide: URL? {
        Bundle.main.url(forResource: "CustomWidgets", withExtension: "txt")
    }

    static func run(_ args: [String]) -> Never {
        if args.first == "render" { WebTools.launchRender(args) }
        do {
            let output = try execute(args, library: .user)
            if args.first == "install" {
                DistributedNotificationCenter.default().postNotificationName(
                    WidgetLibrary.changed, object: nil, userInfo: nil, deliverImmediately: true)
            }
            print(output)
            exit(0)
        } catch {
            FileHandle.standardError.write(Data(("Witty — " + error.localizedDescription + "\n").utf8))
            exit(1)
        }
    }

    static func execute(_ args: [String], library: WidgetLibrary) throws -> String {
        if args.isEmpty || args == ["--help"] { return usage }
        if (2...3).contains(args.count) && args.first == "init" {
            let examples = ["Breeze", "Afterglow", "Miso", "Orbit", "Pressing", "Swell"]
            let requested = args.count == 3 ? args[2] : "Breeze"
            guard let name = examples.first(where: { $0.lowercased() == requested.lowercased() }) else {
                throw WidgetError("Choose a starter from " + examples.joined(separator: ", "))
            }
            guard let starter = Bundle.main.url(forResource: name, withExtension: nil) else {
                throw WidgetError("Starter missing. Use the installed Witty app or Examples in the repo.")
            }
            try FileManager.default.copyItem(at: starter, to: URL(fileURLWithPath: args[1], isDirectory: true))
            return "Created \(name) starter in \(args[1])"
        }
        if args.count == 3 && args.first == "pack" {
            return try WebTools.pack(
                URL(fileURLWithPath: args[1], isDirectory: true), to: URL(fileURLWithPath: args[2]))
        }
        if args == ["guide"] {
            guard let guide else {
                throw WidgetError("Guide missing. See docs/custom-widgets.md in the Witty repo.")
            }
            return try String(contentsOf: guide, encoding: .utf8)
        }
        if args == ["list"] {
            let snapshot = library.scan()
            let names = snapshot.widgets.values.sorted { $0.id < $1.id }.map { "\($0.id)\t\($0.title)" }
            return ([library.folder.path] + names + snapshot.errors.map { "Invalid file — " + $0 }).joined(
                separator: "\n")
        }
        if args.count == 2 && args.first == "validate" {
            let (_, widget) = try WidgetLibrary.read(URL(fileURLWithPath: args[1]))
            return "Valid widget — \(widget.id) (\(widget.type.rawValue))"
        }
        if args.first == "install", args.count == 2 || (args.count == 3 && args.last == "--replace") {
            let id = try library.install(URL(fileURLWithPath: args[1]), replace: args.count == 3)
            return "Installed \(id). Open Witty → View Catalogue → Custom to pin it."
        }
        throw WidgetError(usage)
    }
}
