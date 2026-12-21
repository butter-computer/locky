import ImageIO
import Network
import SwiftUI

struct Wallpaper {
    var image: NSImage?
    var color = Color(hex: 0x89dae1)

    static func load(_ url: URL) -> Wallpaper {
        guard url.isFileURL, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let cg = CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 2048,
                ] as CFDictionary)
        else { return Wallpaper() }
        var result = Wallpaper(image: NSImage(cgImage: cg, size: .zero))
        // Weight saturated midtones above gray highlights and dark shadows.
        let sample = NSBitmapImageRep(cgImage: cg)
        var buckets = Array(repeating: 0.0, count: 36)
        for y in stride(from: 0, to: cg.height, by: max(1, cg.height / 28)) {
            for x in stride(from: 0, to: cg.width, by: max(1, cg.width / 40)) {
                guard let c = sample.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let hue = c.hueComponent
                guard (0...1).contains(hue) else { continue }
                buckets[Int(hue * 36) % 36] += c.saturationComponent * c.brightnessComponent
            }
        }
        if let i = buckets.indices.max(by: { buckets[$0] < buckets[$1] }), buckets[i] > 2 {
            result.color = Color(hue: (Double(i) + 0.5) / 36, saturation: 0.52, brightness: 1)
        }
        return result
    }
}

enum Providers {
    // Only fixed command paths and arguments. Never read tokens or shell configuration.
    static func run(_ paths: [String], _ args: [String], timeout: TimeInterval = 12, limit: Int = 2_097_152)
        -> Data?
    {
        guard !Task.isCancelled, let path = paths.first(where: FileManager.default.isExecutableFile(atPath:))
        else { return nil }
        let task = Process()
        let pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: path)
        task.arguments = args
        task.standardInput = FileHandle.nullDevice
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        var env = ProcessInfo.processInfo.environment
        env["GH_PROMPT_DISABLED"] = "1"
        env["GH_NO_UPDATE_NOTIFIER"] = "1"
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        task.environment = env
        do { try task.run() } catch { return nil }
        // A child can leave stdout open after its parent exits. A blocking read
        // to EOF would keep this provider pending indefinitely.
        let reader = pipe.fileHandleForReading
        let fd = reader.fileDescriptor
        defer {
            try? reader.close()
            if task.isRunning { kill(task.processIdentifier, SIGKILL) }
        }
        guard fcntl(fd, F_SETFL, O_NONBLOCK) != -1 else { return nil }
        let end = ProcessInfo.processInfo.systemUptime + timeout
        var bytes = [UInt8](repeating: 0, count: 16384)
        var data = Data()
        while !Task.isCancelled && ProcessInfo.processInfo.systemUptime < end {
            let count = Darwin.read(fd, &bytes, bytes.count)
            if count > 0 {
                guard data.count + count <= limit else { return nil }
                data.append(contentsOf: bytes.prefix(count))
            } else if count == 0 && !task.isRunning {
                return task.terminationStatus == 0 ? data : nil
            } else if count < 0 && errno != EAGAIN && errno != EINTR {
                return nil
            } else {
                Thread.sleep(forTimeInterval: 0.02)
            }
        }
        return nil
    }

    static func json(_ data: Data?) -> [String: Any] {
        guard let data else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    static func github(_ kinds: Set<WidgetKind>) -> [WidgetKind: Reading] {
        let gh = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"]
        var values = [WidgetKind: Reading]()
        if !kinds.subtracting([.inbox]).isEmpty {
            let query = """
                query {viewer {contributionsCollection {contributionCalendar {totalContributions weeks {contributionDays {contributionCount}}}}
                pullRequests(states:OPEN){totalCount}}
                drafts:search(query:"is:pr is:open is:draft author:@me",type:ISSUE){issueCount}
                direct:search(query:"is:pr is:open user-review-requested:@me",type:ISSUE){issueCount}
                review:search(query:"is:pr is:open review-requested:@me",type:ISSUE){issueCount}}
                """
            typealias Dict = [String: Any]
            let data = json(run(gh, ["api", "graphql", "-f", "query=" + query]))["data"] as? Dict
            let viewer = data?["viewer"] as? Dict
            if let stats = viewer?["contributionsCollection"] as? Dict,
                let calendar = stats["contributionCalendar"] as? Dict,
                let count = calendar["totalContributions"] as? Int, let weeks = calendar["weeks"] as? [Dict]
            {
                let dots = weeks.suffix(9).flatMap { week in
                    (week["contributionDays"] as? [Dict] ?? []).prefix(7).map {
                        min(1_000_000, max(0, $0["contributionCount"] as? Int ?? 0))
                    }
                }
                values[.contributions] = Reading(count.formatted(), "Contributions", dots: dots)
            }
            if let count = (viewer?["pullRequests"] as? Dict)?["totalCount"] as? Int {
                values[.pulls] = Reading(
                    String(count), "Open PRs",
                    extra: ((data?["drafts"] as? Dict)?["issueCount"] as? Int).map(String.init), label: "Draft PRs"
                )
            }
            if let count = (data?["review"] as? Dict)?["issueCount"] as? Int {
                values[.reviews] = Reading(
                    String(count), "PRs to review",
                    extra: ((data?["direct"] as? Dict)?["issueCount"] as? Int).map(String.init),
                    label: "Direct requests")
            }
        }
        if kinds.contains(.inbox),
            let output = run(gh, ["api", "notifications?per_page=100", "--jq", "length"]),
            let count = Int(
                String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
        {
            values[.inbox] = Reading(count == 100 ? "100+" : String(count), "GitHub unread")
        }
        for k in kinds where values[k] == nil { values[k] = Reading("Offline", "Check gh auth") }
        if let inbox = values[.inbox], inbox.value != "Offline" {
            values[.inbox]?.extra = Date().formatted(date: .omitted, time: .shortened)
            values[.inbox]?.extraLabel = "Last checked"
        }
        return values.filter { kinds.contains($0.key) }
    }

    static func fetch(_ url: String) async -> [String: Any] {
        guard !Task.isCancelled, let url = URL(string: url) else { return [:] }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 20
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        do {
            let (bytes, response) = try await session.bytes(for: request)
            let limit = 1_048_576
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                response.expectedContentLength <= limit
            else { return [:] }
            var data = Data()
            for try await byte in bytes {
                guard data.count < limit, !Task.isCancelled else { return [:] }
                data.append(byte)
            }
            return json(data)
        } catch { return [:] }
    }

    static func weather(_ city: City) async -> Reading {
        let (_, lat, lon) = city.location
        let address =
            "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code,is_day"
        var payload = await fetch(address)
        if payload.isEmpty && !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            payload = await fetch(address)
        }
        return weatherReading(payload, city: city)
    }

    static func weatherReading(_ payload: [String: Any], city: City) -> Reading {
        guard let current = payload["current"] as? [String: Any], let temp = current["temperature_2m"] as? Double,
            (-100...100).contains(temp), let code = current["weather_code"] as? Int, (0...99).contains(code)
        else { return Reading("Offline", city.rawValue) }
        let night = current["is_day"] as? Int == 0
        let icon: String
        switch code {
        case 0: icon = night ? "moon.stars.fill" : "sun.max.fill"
        case 1, 2: icon = night ? "cloud.moon.fill" : "cloud.sun.fill"
        case 3: icon = "cloud.fill"
        case 45, 48: icon = "cloud.fog.fill"
        case 71...77, 85, 86: icon = "cloud.snow.fill"
        case 95...99: icon = "cloud.bolt.rain.fill"
        default: icon = "cloud.rain.fill"
        }
        return Reading("\(Int(temp.rounded()))°C", city.rawValue, icon: icon)
    }

    static func service(_ k: WidgetKind) async -> Reading {
        switch k {
        case .docker:
            let socket = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
                ".docker/run/docker.sock"
            ).path
            let paths = ["/opt/homebrew/bin/docker", "/usr/local/bin/docker"]
            if let data = run(paths, ["--host", "unix://" + socket, "ps", "-q"]) {
                return Reading(String(data.split(separator: 10).count), "Containers")
            }
        case .ollama:
            if let models = await fetch("http://127.0.0.1:11434/api/ps")["models"] as? [[String: Any]] {
                return Reading(String(models.count), "Ollama loaded")
            }
        case .tailscale:
            if let state = json(
                run(["/Applications/Tailscale.app/Contents/MacOS/Tailscale"], ["status", "--json"]))[
                    "BackendState"] as? String
            {
                return Reading(state == "Running" ? "Online" : state, "Tailscale")
            }
        case .warp:
            if let data = run(["/Applications/Cloudflare WARP.app/Contents/Resources/warp-cli"], ["status"]),
                let first = String(decoding: data, as: UTF8.self).split(separator: "\n").first
            {
                if first.contains("Disconnected") { return Reading("Off", "WARP") }
                if first.contains("Connected") { return Reading("On", "WARP") }
                return Reading("Waiting", "WARP")
            }
        default: break
        }
        return Reading("Offline", k.title)
    }

    static func mac(_ kinds: Set<WidgetKind>) -> [WidgetKind: Reading] {
        var values = [WidgetKind: Reading]()
        if kinds.contains(.running) || kinds.contains(where: { $0.appID != nil }) {
            let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
            if kinds.contains(.running) { values[.running] = Reading(String(apps.count), "Open apps") }
            for k in kinds {
                guard let id = k.appID else { continue }
                let date = apps.first { $0.bundleIdentifier == id }?.launchDate
                values[k] = Reading(
                    date.map { Reading.duration(-$0.timeIntervalSinceNow) } ?? "Closed", k.title,
                    extra: date?.formatted(date: .omitted, time: .shortened), label: "Opened at")
            }
        }
        if kinds.contains(.battery) {
            if let b = Battery.read() {
                values[.battery] = Reading(
                    "\(b.percent)%", b.status, Double(b.percent) / 100, icon: b.pluggedIn ? "bolt.fill" : nil)
            } else {
                values[.battery] = Reading("AC", "Power adapter")
            }
        }
        var load = [Double](repeating: 0, count: 3)
        if kinds.contains(.load), getloadavg(&load, 3) > 0 {
            values[.load] = Reading(
                String(format: "%.2f", load[0]), "1 min load",
                min(1, load[0] / Double(ProcessInfo.processInfo.processorCount)))
        }
        let disk = URL(fileURLWithPath: "/")
        if kinds.contains(.storage),
            let cap = try? disk.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]),
            let total = cap.volumeTotalCapacity, let free = cap.volumeAvailableCapacity, total > 0
        {
            values[.storage] = Reading(
                "\(free/1_000_000_000) GB", "Disk free", Double(free) / Double(total),
                extra: "\((total-free)/1_000_000_000) GB", label: "Disk used")
        }
        guard kinds.contains(.memory) else { return values }
        var vm = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: vm) / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let status = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        if status == KERN_SUCCESS {
            let bytes = (Double(vm.active_count) + Double(vm.wire_count)) * Double(vm_kernel_page_size)
            let ratio = min(1, bytes / Double(ProcessInfo.processInfo.physicalMemory))
            values[.memory] = Reading("\(Int(ratio*100))%", "Active + wired", ratio)
        }
        return values
    }
}

// Tokens let a hidden widget discard data even if it was re-enabled while
// a previous batch was running. Other widgets in that batch can still finish.
struct PendingRequests {
    private var tokens: [WidgetKind: UUID] = [:]

    func contains(_ kind: WidgetKind) -> Bool { tokens[kind] != nil }

    mutating func begin(_ kinds: Set<WidgetKind>) -> UUID {
        let id = UUID()
        for kind in kinds { tokens[kind] = id }
        return id
    }

    // A GitHub request can still be serving other visible pins.
    @discardableResult mutating func invalidate(_ kind: WidgetKind) -> UUID? {
        guard let id = tokens.removeValue(forKey: kind), !tokens.values.contains(id) else { return nil }
        return id
    }

    mutating func finish(_ id: UUID, results: [WidgetKind: Reading]) -> [WidgetKind: Reading] {
        let accepted = results.filter { tokens[$0.key] == id }
        tokens = tokens.filter { $0.value != id }
        return accepted
    }
}

final class Feed: NSObject, ObservableObject {
    @Published var values: [WidgetKind: Reading] = [:]
    @Published var wallpaper = Wallpaper()
    private var modified = [WidgetKind: ContinuousClock.Instant]()
    private var pending = PendingRequests()
    private var jobs: [UUID: Task<[WidgetKind: Reading], Never>] = [:]
    private var network: NWPathMonitor?
    private var enabled = Set<WidgetKind>()
    private var city: City?
    private var monitorStarted = false
    private(set) var lastArt: URL?
    @Published private(set) var loadingWallpaper = false
    private var requestID = UUID()
    private var keepWallpaperImage = false
    private var sampledArt: URL?
    func releaseWallpaperImage() {
        keepWallpaperImage = false
        if wallpaper.image != nil { wallpaper.image = nil }
    }
    func refreshBattery() {
        if let battery = Providers.mac([.battery])[.battery], values[.battery] != battery {
            values[.battery] = battery
        }
    }

    // A previous selection may grant access to this file, but never decides which image to show.
    static func currentImage(_ desktop: URL?, bookmark: Data?) -> URL? {
        guard let desktop, desktop.isFileURL else { return nil }
        var stale = false
        if let bookmark,
            let prior = try? URL(
                resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting],
                relativeTo: nil, bookmarkDataIsStale: &stale),
            !stale, prior.standardizedFileURL == desktop.standardizedFileURL
        {
            return prior
        }
        return desktop
    }

    func refreshWallpaper(force: Bool = false, keepImage: Bool = true) {
        guard let screen = NSScreen.screens.first else { return }
        let desktop = NSWorkspace.shared.desktopImageURL(for: screen)
        let fill = NSWorkspace.shared.desktopImageOptions(for: screen)?[.fillColor] as? NSColor
        let fallback = Wallpaper(
            color: Color(nsColor: fill?.blended(withFraction: 0.32, of: .white) ?? .controlAccentColor))
        let url = Self.currentImage(desktop, bookmark: UserDefaults.standard.data(forKey: "previewBookmark"))
        keepWallpaperImage = keepImage
        if lastArt == url
            && (loadingWallpaper
                || (!force && (wallpaper.image != nil || (!keepImage && sampledArt == url && url != nil))))
        {
            return
        }
        let changed = lastArt != url
        if changed { sampledArt = nil }
        lastArt = url
        let token = UUID()
        requestID = token
        guard let url else {
            wallpaper = fallback
            loadingWallpaper = false
            return
        }
        if changed { wallpaper = fallback }
        loadingWallpaper = true
        Task { @MainActor [weak self] in
            let result = await Task.detached(priority: .userInitiated) { Wallpaper.load(url) }.value
            guard let self, self.requestID == token else { return }
            self.sampledArt = result.image == nil ? nil : url
            var next = result.image == nil ? fallback : result
            if !self.keepWallpaperImage { next.image = nil }
            self.wallpaper = next
            self.loadingWallpaper = false
        }
    }

    func start() {
        if monitorStarted { return }
        monitorStarted = true
        for name in ["com.spotify.client.PlaybackStateChanged", "com.apple.Music.playerInfo"] {
            DistributedNotificationCenter.default().addObserver(
                self, selector: #selector(track(_:)), name: .init(name), object: nil)
        }
    }

    private func observeNetwork(_ active: Bool) {
        guard active != (network != nil) else { return }
        network?.cancel()
        network = nil
        guard active else { return }
        let network = NWPathMonitor()
        self.network = network
        network.pathUpdateHandler = { [weak self, weak network] path in
            guard let self, let network, network === self.network else { return }
            let label =
                path.status != .satisfied
                ? "Offline"
                : path.usesInterfaceType(.wifi)
                    ? "Wi-Fi" : path.usesInterfaceType(.wiredEthernet) ? "Ethernet" : "Online"
            if self.values[.network]?.value != label { self.values[.network] = Reading(label, "Network") }
        }
        network.start(queue: .main)
    }

    @objc func track(_ n: Notification) {
        guard enabled.contains(.music) else { return }
        let spotify = n.name.rawValue.contains("spotify")
        let playing = n.userInfo?["Player State"] as? String == "Playing"
        let title = n.userInfo?["Name"] as? String
        values[.music] = Reading(
            playing ? String((title ?? "Playing").prefix(60)) : "Paused", spotify ? "Spotify" : "Music", long: true
        )
    }

    func refresh(_ design: Design, force: Bool = false, local: Bool = true) {
        WebFeeds.shared.sync(Set(design.shown.flatMap { $0.kind.webWidget?.sources ?? [] }), force: force)
        let active = Set(design.shown.map(\.kind))
        var invalid = enabled.subtracting(active)
        enabled = active
        observeNetwork(active.contains(.network))
        if city != design.city {
            city = design.city
            invalid.insert(.weather)
        }
        var next = values
        for kind in invalid {
            if let id = pending.invalidate(kind) { jobs.removeValue(forKey: id)?.cancel() }
            modified[kind] = nil
            next[kind] = nil
        }
        // A hidden pin can still be selected in the inspector. Keep its local preview
        // available without enabling any of its background API requests.
        if local { next.merge(Providers.mac(Set(design.tiles.map(\.kind)))) { _, new in new } }
        let player = next[.music]?.caption == "Music" ? "com.apple.Music" : "com.spotify.client"
        if !enabled.contains(.music) || next[.music] == nil
            || !NSWorkspace.shared.runningApplications.contains(where: { player == $0.bundleIdentifier })
        {
            next[.music] = Reading("Idle", "Now playing")
        }
        if values != next { values = next }
        func due(_ k: WidgetKind, _ seconds: Int) -> Bool {
            guard enabled.contains(k), !pending.contains(k) else { return false }
            guard !force, let previous = modified[k] else { return true }
            return previous.duration(to: .now) >= .seconds(seconds)
        }
        let gh = Set(enabled.filter { $0.section == .github && due($0, 300) })
        if !gh.isEmpty { request(gh) { Providers.github(gh) } }
        for kind in [WidgetKind.docker, .ollama, .tailscale, .warp] where due(kind, 60) {
            request([kind]) { [kind] in
                var value = await Providers.service(kind)
                value.extra = Date().formatted(date: .omitted, time: .shortened)
                value.extraLabel = "Last checked"
                return [kind: value]
            }
        }
        if due(.weather, values[.weather]?.value == "Offline" ? 90 : 1200) {
            let location = design.city
            request([.weather]) { [.weather: await Providers.weather(location)] }
        }
    }

    private func request(
        _ kinds: Set<WidgetKind>,
        fetch: @escaping () async -> [WidgetKind: Reading]
    ) {
        let id = pending.begin(kinds)
        let job = Task.detached(priority: .utility) { await fetch() }
        jobs[id] = job
        Task { @MainActor [weak self] in
            let results = await job.value
            guard let self else { return }
            self.jobs[id] = nil
            let accepted = self.pending.finish(id, results: results)
            guard !accepted.isEmpty else { return }
            for key in accepted.keys { self.modified[key] = .now }
            self.values.merge(accepted) { _, new in new }
        }
    }

    deinit {
        network?.cancel()
        for job in jobs.values { job.cancel() }
    }
}
