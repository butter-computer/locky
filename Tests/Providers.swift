import Foundation

func checkProviders() {
    let local = Feed()
    var layout = Design(tiles: [Tile(kind: .battery)])
    for _ in 0..<1000 { local.refresh(layout, local: false) }
    check(local.values[.battery] == nil, "no Mac sampling during 1,000 idle refreshes")
    local.refresh(layout)
    check(
        local.values[.battery] != nil && local.values[.storage] == nil && local.values[.memory] == nil,
        "sample only requested Mac readings on return")
    layout.tiles.removeAll()
    local.refresh(layout, local: false)
    check(local.values[.battery] == nil, "drop removed local reading")
    var pending = PendingRequests()
    let batch = pending.begin([.pulls, .reviews])
    check(pending.invalidate(.pulls) == nil, "keep shared batch alive")
    let fresh = pending.begin([.pulls])
    let sample = Reading("1", "Open")
    let accepted = pending.finish(batch, results: [.pulls: sample, .reviews: sample])
    check(accepted == [.reviews: sample] && pending.contains(.pulls), "drop stale results by widget")
    check(pending.finish(fresh, results: [.pulls: sample]) == [.pulls: sample], "accept latest response")
    let old = pending.begin([.weather])
    check(pending.invalidate(.weather) == old, "cancel unused batch")
    check(pending.finish(old, results: [.weather: sample]).isEmpty, "ignore a hidden or replaced city")

    for temp in [Double.nan, .infinity, -1e20, 200] {
        let result = Providers.weatherReading(
            ["current": ["temperature_2m": temp, "weather_code": 0] as [String: Any]], city: .ny)
        check(result == Reading("Offline", "New York"), "malformed temperature")
    }
    let night = Providers.weatherReading(
        ["current": ["temperature_2m": -3.7, "weather_code": 0, "is_day": 0] as [String: Any]], city: .ny)
    check(night.icon == "moon.stars.fill" && night.value == "-4°C", "night reading")
    check(Providers.json(Data("invalid".utf8)).isEmpty, "malformed payload")
    check(Providers.run(["/bin/echo"], ["hello"]) == Data("hello\n".utf8), "successful process")
    check(Providers.run(["/bin/echo"], ["hello"], limit: 4) == nil, "oversized output")
    check(Providers.run(["/usr/bin/false"], []) == nil, "failed process")
    check(Providers.run([], []) == nil, "missing tool")
    let start = ProcessInfo.processInfo.systemUptime
    check(Providers.run(["/bin/sleep"], ["5"], timeout: 0.12) == nil, "timeout")
    check(ProcessInfo.processInfo.systemUptime - start < 3, "deadline enforced")
    print("Provider fixtures passed: stale batches, malformed weather, process limits and timeout")
}
