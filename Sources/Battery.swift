import IOKit.ps
import SwiftUI

struct Battery {
    let percent: Int
    let charging: Bool
    let pluggedIn: Bool

    var status: String {
        if charging { return "Charging" }
        if pluggedIn { return percent == 100 ? "Fully charged" : "Plugged in" }
        return "On battery"
    }

    static func read() -> Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [AnyObject]
        else { return nil }

        for source in sources {
            guard
                let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let charge = details[kIOPSCurrentCapacityKey] as? Int,
                let full = details[kIOPSMaxCapacityKey] as? Int, full > 0
            else { continue }
            return Battery(
                percent: Int(min(100, max(0, 100 * Double(charge) / Double(full))).rounded()),
                charging: details[kIOPSIsChargingKey] as? Bool ?? false,
                pluggedIn: details[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}
