import CryptoKit
import Foundation

func checkUpdates() throws {
    let key = Curve25519.Signing.PrivateKey()
    let publicKey = key.publicKey.rawRepresentation.base64EncodedString()
    let revision = String(repeating: "d", count: 40)
    func manifest(_ version: String = "1.13.0", _ build: Int = 25, _ sha: String) throws -> Data {
        let payload = "Witty\n\(version)\n\(build)\n\(sha)\n"
        let signature = try key.signature(for: Data(payload.utf8))
        return try JSONSerialization.data(withJSONObject: [
            "version": version, "build": build, "revision": sha, "signature": signature.base64EncodedString(),
        ])
    }
    let valid = try manifest("1.13.0", 25, revision)
    let release = try AppRelease.verified(valid, key: publicKey)
    check(release.version == "1.13.0" && release.revision == revision, "read signed update")
    check(release.isNewer(than: 24) && !release.isNewer(than: 25) && !release.isNewer(than: 26), "no downgrade")
    check((try? AppRelease.verified(valid)) == nil, "reject third-party signer")
    for bad in try [
        manifest("1.13.0", 25, "main"), manifest("1.13.0", 25, revision + "\n"),
        manifest("1.13.0", 0, revision), manifest("1.2\n3", 25, revision),
        Data(count: 4097), Data("{}".utf8),
    ] {
        check((try? AppRelease.verified(bad, key: publicKey)) == nil, "reject malformed updates")
    }
    for (field, value) in [
        "build": 26, "version": "1.13.1", "revision": String(repeating: "e", count: 40), "signature": "AAAA",
    ] as [String: Any] {
        var changed = try JSONSerialization.jsonObject(with: valid) as! [String: Any]
        changed[field] = value
        let data = try JSONSerialization.data(withJSONObject: changed)
        check((try? AppRelease.verified(data, key: publicKey)) == nil, "reject changed \(field)")
    }
    if FileManager.default.fileExists(atPath: "Update.json") {
        _ = try AppRelease.verified(Data(contentsOf: URL(fileURLWithPath: "Update.json")))
    }
    print("Updates passed: signature, version rules, tampering and malformed metadata")
}
