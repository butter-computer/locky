import Foundation

struct WebSource: Decodable, Equatable, Hashable {
    let name: String
    let url: String
    let refreshSeconds: Int

    func validate() throws {
        guard name.range(of: #"\A[a-z][a-z0-9_]{0,23}\z"#, options: .regularExpression) != nil,
            name != "constructor", name != "prototype"
        else {
            throw WidgetError("Use a short lowercase source name, starting with a letter.")
        }
        guard (30...86400).contains(refreshSeconds) else {
            throw WidgetError("refreshSeconds must be between 30 and 86400.")
        }
        guard url.utf8.count <= 2048, let parts = URLComponents(string: url),
            parts.scheme == "https", parts.port == nil || parts.port == 443, parts.user == nil,
            parts.password == nil, parts.fragment == nil, let host = parts.host?.lowercased(),
            host.range(of: #"\A(?:[a-z0-9-]+\.)+[a-z]{2,63}\z"#, options: .regularExpression) != nil,
            !["local", "localhost", "internal", "lan", "home", "arpa", "onion"].contains(
                String(host.split(separator: ".").last ?? "")),
            parts.url?.host?.lowercased() == host
        else {
            throw WidgetError("Use an HTTPS API hostname without credentials, fragments or custom ports.")
        }
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

enum WidgetHTTP {
    static let limit = 256 * 1024

    static func publicAddress(_ addr: UnsafePointer<sockaddr>) -> Bool {
        switch Int32(addr.pointee.sa_family) {
        case AF_INET:
            let ip = UInt32(bigEndian: UnsafeRawPointer(addr).load(as: sockaddr_in.self).sin_addr.s_addr)
            let first = ip >> 24
            let second = (ip >> 16) & 255
            return ![0, 10, 127].contains(first) && first < 224
                && !(first == 100 && (64...127).contains(second)) && !(first == 169 && second == 254)
                && !(first == 172 && (16...31).contains(second)) && !(first == 192 && [0, 168].contains(second))
                && !(first == 198 && (18...19).contains(second))
        case AF_INET6:
            let ip = UnsafeRawPointer(addr).load(as: sockaddr_in6.self).sin6_addr
            return withUnsafeBytes(of: ip) { ($0[0] & 0xe0) == 0x20 }
        default: return false
        }
    }

    static func resolvesPublicly(_ host: String) -> Bool {
        var list: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, nil, &list) == 0, let first = list else { return false }
        defer { freeaddrinfo(first) }
        while let entry = list?.pointee {
            guard let addr = entry.ai_addr, publicAddress(addr) else { return false }
            list = entry.ai_next
        }
        return true
    }

    static func fetch(_ source: WebSource) async throws -> Data {
        try source.validate()
        guard let url = URL(string: source.url), let host = url.host,
            await Task.detached(priority: .utility, operation: { resolvesPublicly(host) }).value
        else {
            throw WidgetError("API host unavailable or non-public.")
        }
        try Task.checkCancellation()
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        let session = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
            response.expectedContentLength <= limit
        else { throw WidgetError("API rejected the request or returned too much data.") }
        var data = Data()
        for try await byte in bytes {
            guard data.count < limit else { throw WidgetError("API response exceeds 256 KiB.") }
            data.append(byte)
        }
        _ = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
        return data
    }
}

struct WebReading: Equatable {
    var data: Data?
    var updated: Date?
    var failed = false

    var payload: [String: Any] {
        var result: [String: Any] = [
            "status": failed ? (data == nil ? "error" : "stale") : (data == nil ? "loading" : "ready")
        ]
        if let data { result["data"] = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) }
        if let updated { result["updatedAt"] = updated.timeIntervalSince1970 * 1000 }
        return result
    }
}

// One cancellable poller per distinct source, shared by editor and lock-screen views.
final class WebFeeds: ObservableObject {
    static let shared = WebFeeds()
    @Published private(set) var readings: [WebSource: WebReading] = [:]
    private var requests: [WebSource: Task<Void, Never>] = [:]
    private let fetch: (WebSource) async throws -> Data

    init(fetch: @escaping (WebSource) async throws -> Data = WidgetHTTP.fetch) { self.fetch = fetch }

    func sync(_ sources: Set<WebSource>, force: Bool = false) {
        for key in Array(requests.keys) where force || !sources.contains(key) {
            requests.removeValue(forKey: key)?.cancel()
            if !sources.contains(key) { readings[key] = nil }
        }
        for source in sources where requests[source] == nil {
            requests[source] = Task { @MainActor [weak self, fetch] in
                while !Task.isCancelled {
                    do {
                        let data = try await fetch(source)
                        guard !Task.isCancelled else { return }
                        self?.readings[source] = WebReading(data: data, updated: Date())
                    } catch {
                        guard !Task.isCancelled else { return }
                        self?.readings[source, default: WebReading()].failed = true
                    }
                    try? await Task.sleep(for: .seconds(source.refreshSeconds))
                }
            }
        }
    }

    deinit { for request in requests.values { request.cancel() } }
}
