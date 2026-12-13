import Foundation

/// A phone build installed from Xcode with the free team stops opening 7 days after install.
/// TestFlight and Mac builds don't expire this way.
public enum BuildExpiry {
    public static let freeTeamDays = 7

    public enum Status: Equatable, Sendable {
        /// Whole calendar days left: 0 = expires today, 1 = tomorrow.
        case left(days: Int)
        case expired
    }

    /// When the build on this device stops opening, or nil when it doesn't expire.
    public static func date(device: String, install: DeviceInstall) -> Date? {
        guard device.hasPrefix("iPhone") || device.hasPrefix("iPad"),
              ["local", "debug"].contains(install.channel) else { return nil }
        return install.date.addingTimeInterval(TimeInterval(freeTeamDays * 24 * 60 * 60))
    }

    public static func status(device: String, install: DeviceInstall, now: Date, calendar: Calendar = .current) -> Status? {
        guard let expiry = date(device: device, install: install) else { return nil }
        if expiry <= now { return .expired }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: expiry)).day ?? 0
        return .left(days: max(0, days))
    }
}
