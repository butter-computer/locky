import AppKit

// Private SkyLight API. Use a dedicated space for the nonactivating widget panels.
// If an OS update breaks this, keep the menu working and report the failure.
final class LockSpace {
    private typealias Connection = @convention(c) () -> Int32
    private typealias Create = @convention(c) (Int32, Int32, Int32) -> UInt64
    private typealias SetLevel = @convention(c) (Int32, UInt64, Int32) -> Void
    private typealias GetLevel = @convention(c) (Int32, UInt64) -> Int32
    private typealias Show = @convention(c) (Int32, CFArray) -> Void
    private typealias Move = @convention(c) (Int32, UInt64, CFArray, Int32) -> Void
    private typealias Membership = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?

    private let connection: Int32
    private let space: UInt64
    private let move: Move
    private let membership: Membership
    private let level: GetLevel
    private let notificationLevel: Int32 = 400

    private static let framework = dlopen(
        "/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight", RTLD_NOW)

    init?() {
        guard let handle = Self.framework,
            let mainConnection = dlsym(handle, "SLSMainConnectionID"),
            let create = dlsym(handle, "SLSSpaceCreate"),
            let setLevel = dlsym(handle, "SLSSpaceSetAbsoluteLevel"),
            let getLevel = dlsym(handle, "SLSSpaceGetAbsoluteLevel"),
            let show = dlsym(handle, "SLSShowSpaces"),
            let attach = dlsym(handle, "SLSSpaceAddWindowsAndRemoveFromSpaces"),
            let query = dlsym(handle, "SLSCopySpacesForWindows")
        else { return nil }

        move = unsafeBitCast(attach, to: Move.self)
        membership = unsafeBitCast(query, to: Membership.self)
        level = unsafeBitCast(getLevel, to: GetLevel.self)
        connection = unsafeBitCast(mainConnection, to: Connection.self)()
        space = unsafeBitCast(create, to: Create.self)(connection, 1, 0)
        guard space != 0 else { return nil }
        unsafeBitCast(setLevel, to: SetLevel.self)(connection, space, notificationLevel)
        guard level(connection, space) == notificationLevel else { return nil }
        unsafeBitCast(show, to: Show.self)(connection, [space] as CFArray)
    }

    func attach(_ panel: NSPanel) {
        move(connection, space, [panel.windowNumber] as CFArray, 7)
    }

    func contains(_ panel: NSPanel) -> Bool {
        let ids = [panel.windowNumber] as CFArray
        let spaces = membership(connection, 15, ids)?.takeRetainedValue() as? [UInt64]
        return spaces?.contains(space) == true && level(connection, space) == notificationLevel
    }
}
