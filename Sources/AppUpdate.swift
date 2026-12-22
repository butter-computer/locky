import CryptoKit
import SwiftUI

struct AppRelease: Decodable, Equatable {
    let version: String
    let build: Int
    let revision: String
    let signature: Data

    static let publicKey = "Mck26G6oIi+KLKz38/FAMxqrH3KMocvsIemZNgWDbFM="
    static let feed = URL(string: "https://raw.githubusercontent.com/butter-computer/witty/main/Update.json")!

    static func verified(_ data: Data, key: String = publicKey) throws -> AppRelease {
        guard data.count <= 4096, let release = try? JSONDecoder().decode(Self.self, from: data),
            release.build > 0, release.build <= Int(Int32.max),
            release.version.range(of: #"\A[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}\z"#, options: .regularExpression)
                != nil,
            release.revision.range(of: #"\A[a-f0-9]{40}\z"#, options: .regularExpression) != nil,
            let raw = Data(base64Encoded: key),
            let signer = try? Curve25519.Signing.PublicKey(rawRepresentation: raw)
        else { throw UpdateError.invalid }
        let payload = "Witty\n\(release.version)\n\(release.build)\n\(release.revision)\n"
        guard signer.isValidSignature(release.signature, for: Data(payload.utf8)) else {
            throw UpdateError.invalid
        }
        return release
    }

    static func latest() async throws -> AppRelease {
        var request = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.unavailable }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 4096 else { throw UpdateError.invalid }
            data.append(byte)
        }
        return try verified(data)
    }

    func isNewer(than current: Int) -> Bool { build > current }

    func install(over current: Int) async throws {
        let installed = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
            "Applications/Witty.app")
        guard isNewer(than: current),
            Bundle.main.bundleURL.standardizedFileURL.path == installed.standardizedFileURL.path,
            let script = Bundle.main.url(forResource: "Update", withExtension: "zsh")
        else { throw UpdateError.location }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-f", script.path, revision, version, String(build), String(current)]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let status: Int32 = try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
            do { try process.run() } catch { continuation.resume(throwing: error) }
        }
        switch status {
        case 0: return
        case 10: throw UpdateError.tools
        case 11: throw UpdateError.download
        case 12: throw UpdateError.invalid
        case 13: throw UpdateError.build
        default: throw UpdateError.install
        }
    }
}

enum UpdateError: LocalizedError {
    case unavailable, invalid, location, tools, download, build, install
    var errorDescription: String? {
        switch self {
        case .unavailable: return "GitHub couldn’t provide the update list. Try again later."
        case .invalid: return "Witty couldn’t verify this update. Nothing was installed."
        case .location: return "Open the installed copy of Witty in your Applications folder to update it."
        case .tools: return "Install or update Apple’s Command Line Tools, then try again."
        case .download:
            return "Witty couldn’t download the update from GitHub. Check your connection and try again."
        case .build: return "The new version couldn’t be built or tested. Your current version is still installed."
        case .install: return "Witty couldn’t start the installer. Reopen Witty and try again."
        }
    }
}

@MainActor
final class AppUpdater: ObservableObject {
    enum Phase: Equatable {
        case checking, current
        case available(AppRelease)
        case installing, restarting
        case failed(String)
    }

    @Published private(set) var phase = Phase.checking
    private var window: NSWindow?
    private var task: Task<Void, Never>?
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "development"
    private let build = Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "") ?? 0

    func show() {
        if window == nil {
            let panel = NSWindow(contentViewController: NSHostingController(rootView: UpdateView(updater: self)))
            panel.title = "Witty Updates"
            panel.styleMask = [.titled, .closable]
            panel.isReleasedWhenClosed = false
            panel.center()
            window = panel
        }
        if window?.isVisible != true { checkNow() }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func close() { window?.close() }

    func checkNow() {
        guard task == nil, phase != .restarting else { return }
        phase = .checking
        task = Task {
            defer { task = nil }
            do {
                let release = try await AppRelease.latest()
                phase = release.isNewer(than: build) ? .available(release) : .current
            } catch { phase = .failed(error.localizedDescription) }
        }
    }

    func install() {
        guard task == nil, case .available(let release) = phase else { return }
        phase = .installing
        task = Task {
            defer { task = nil }
            do {
                try await release.install(over: build)
                phase = .restarting
                // Success ends this process. If the job could not stop us, allow another attempt.
                try await Task.sleep(for: .seconds(20))
                phase = .failed(UpdateError.install.localizedDescription)
            } catch { phase = .failed(error.localizedDescription) }
        }
    }
}

private struct UpdateView: View {
    @ObservedObject var updater: AppUpdater
    var body: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 76, height: 76)
                .accessibilityHidden(true)
            switch updater.phase {
            case .checking:
                message("Checking for updates…", "Witty \(updater.version)")
                ProgressView().controlSize(.small)
            case .current:
                message("You’re up to date", "Witty \(updater.version) is installed on this Mac.")
                Button("Done", action: updater.close).keyboardShortcut(.defaultAction)
            case .available(let release):
                message(
                    "Witty \(release.version) is available",
                    "You have \(updater.version). Witty will download and build the update from GitHub, then restart. Your widgets and layout will stay in place."
                )
                HStack {
                    Button("Later", action: updater.close).keyboardShortcut(.cancelAction)
                    Button("Update & Restart", action: updater.install).keyboardShortcut(.defaultAction)
                }
            case .installing, .restarting:
                message(
                    updater.phase == .installing ? "Preparing your update…" : "Restarting Witty…",
                    "This can take a few minutes. You can close this window while Witty finishes.")
                ProgressView().controlSize(.small)
            case .failed(let reason):
                message("Couldn’t update Witty", reason)
                HStack {
                    Button("Close", action: updater.close).keyboardShortcut(.cancelAction)
                    Button("Try Again", action: updater.checkNow).keyboardShortcut(.defaultAction)
                }
            }
        }.multilineTextAlignment(.center).padding(24).frame(width: 380, height: 300)
    }

    private func message(_ title: String, _ detail: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.title3.bold())
            Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
