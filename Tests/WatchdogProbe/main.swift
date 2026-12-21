import AppKit

// A disposable accessory app. Keep the real heartbeat and AppKit run loop,
// without loading any of the user's preferences, panels or custom widgets.
guard CommandLine.arguments.dropFirst().first == "--login-agent" else { exit(2) }
let watchdog = Watchdog()
watchdog.start()
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
func marker(_ name: String) -> URL { directory.appendingPathComponent(name) }
func record(_ name: String) {
    try! Data(String(getpid()).utf8).write(to: marker(name), options: .atomic)
}

let commands = Timer(timeInterval: 0.15, repeats: true) { _ in
    for command in ["block", "pause", "quit"] {
        guard FileManager.default.fileExists(atPath: marker(command).path) else { continue }
        try! FileManager.default.removeItem(at: marker(command))
        record(command + "-started")
        switch command {
        case "block": Thread.sleep(forTimeInterval: 180)
        case "pause":
            Thread.sleep(forTimeInterval: 31)
            record("resumed")
        default:
            watchdog.stop()
            exit(0)
        }
    }
    record("pid")
}
RunLoop.main.add(commands, forMode: .common)
app.run()
