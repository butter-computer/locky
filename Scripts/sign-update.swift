import CryptoKit
import Foundation

// Run from a clean repository after committing the new build. Never put the private key in the checkout.
func git(_ arguments: String...) throws -> String {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    process.arguments = arguments
    process.standardOutput = output
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { exit(1) }
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

func publishManifest() throws {
    guard try git("status", "--porcelain").isEmpty else {
        print("Commit the build before signing.")
        exit(1)
    }
    let revision = try git("rev-parse", "HEAD")
    let output = URL(fileURLWithPath: "Update.json")
    guard let info = NSDictionary(contentsOfFile: "Info.plist"),
        let version = info["CFBundleShortVersionString"] as? String,
        let number = info["CFBundleVersion"] as? String, let build = Int(number), build > 0,
        version.range(of: #"\A[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}\z"#, options: .regularExpression) != nil
    else {
        print("Invalid version or build.")
        exit(1)
    }
    if FileManager.default.fileExists(atPath: output.path) {
        let previous = try JSONSerialization.jsonObject(with: Data(contentsOf: output)) as? [String: Any]
        guard let last = previous?["build"] as? Int, build > last else {
            print("Increment CFBundleVersion before publishing a new update.")
            exit(1)
        }
    }
    let keyFile = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
        ".config/witty-release/ed25519")
    let key = try Curve25519.Signing.PrivateKey(rawRepresentation: Data(contentsOf: keyFile))
    let source = try String(contentsOfFile: "Sources/AppUpdate.swift", encoding: .utf8)
    guard source.contains("static let publicKey = \"\(key.publicKey.rawRepresentation.base64EncodedString())\"")
    else {
        print("The release signing key does not match Witty.")
        exit(1)
    }
    let message = "Witty\n\(version)\n\(build)\n\(revision)\n"
    let signature = try key.signature(for: Data(message.utf8))
    let release: [String: Any] = [
        "version": version, "build": build, "revision": revision, "signature": signature.base64EncodedString(),
    ]
    var data = try JSONSerialization.data(
        withJSONObject: release, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    data.append(10)
    try data.write(to: output, options: .atomic)
    print("Signed Witty \(version) build \(build) at \(revision). Commit Update.json to publish it.")
}

do { try publishManifest() } catch {
    print("Signing failed. \(error.localizedDescription)")
    exit(1)
}
