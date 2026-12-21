import Foundation

// Only the installed login job has a supervisor that will replace a stopped app.
final class Watchdog {
    private var helper: Process?
    private var writer: FileHandle?
    private var timer: Timer?

    func start() {
        guard timer == nil else { return }
        pulse()
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in self?.pulse() }
        timer.tolerance = 0.5
        self.timer = timer
        // A menu, window drag or modal sheet can keep a different run-loop mode active.
        RunLoop.main.add(timer, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        try? writer?.close()
        writer = nil
        helper = nil
    }

    private func pulse() {
        if helper?.isRunning != true {
            try? writer?.close()
            writer = nil
            guard let executable = Bundle.main.executableURL else { return }
            let child = Process()
            child.executableURL = executable.deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Helpers/WittyWatchdog")
            let pipe = Pipe()
            let fd = pipe.fileHandleForWriting.fileDescriptor
            guard fcntl(fd, F_SETNOSIGPIPE, 1) == 0, fcntl(fd, F_SETFL, O_NONBLOCK) == 0 else { return }
            child.standardInput = pipe
            do { try child.run() } catch { return }
            helper = child
            writer = pipe.fileHandleForWriting
        }
        guard let writer else { return }
        var byte: UInt8 = 1
        // A delayed or lost helper must never block or interrupt the UI.
        _ = Darwin.write(writer.fileDescriptor, &byte, 1)
    }

    deinit { stop() }
}
