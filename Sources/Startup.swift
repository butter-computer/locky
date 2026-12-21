import Foundation

// A successful Quit clears the window immediately. Old attempts expire even if
// the previous process disappeared without a termination notification.
struct Startup {
    let defaults: UserDefaults
    private let key = "recentLaunches"

    func needsRecovery(now: Date = Date()) -> Bool {
        let recent = (defaults.array(forKey: key) as? [Date] ?? []).filter {
            (0..<120).contains(now.timeIntervalSince($0))
        }
        defaults.set(Array(recent.suffix(2)) + [now], forKey: key)
        return recent.count >= 3
    }

    func clear() { defaults.removeObject(forKey: key) }
}
