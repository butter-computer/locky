import AppKit

enum WidgetCommand {
    static let usage = """
        Locky custom widgets
          widgets guide                    Read the format and examples
          widgets list                     List installed widgets and validation errors
          widgets validate FILE            Check a JSON widget without installing
          widgets install FILE [--replace] Add or explicitly update a widget
        """
    static var guide: URL? {
        Bundle.main.url(forResource: "CustomWidgets", withExtension: "txt")
    }

    static func run(_ args: [String]) -> Never {
        do {
            let output = try execute(args, library: .user)
            if args.first == "install" {
                DistributedNotificationCenter.default().postNotificationName(
                    WidgetLibrary.changed, object: nil, userInfo: nil, deliverImmediately: true)
            }
            print(output)
            exit(0)
        } catch {
            FileHandle.standardError.write(Data(("Locky — " + error.localizedDescription + "\n").utf8))
            exit(1)
        }
    }

    static func execute(_ args: [String], library: WidgetLibrary) throws -> String {
        if args.isEmpty || args == ["--help"] { return usage }
        if args == ["guide"] {
            guard let guide else {
                throw WidgetError("Guide missing. See docs/custom-widgets.md in the Locky repo.")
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
            return "Installed \(id). Open Locky → View All → Custom to pin it."
        }
        throw WidgetError(usage)
    }
}
