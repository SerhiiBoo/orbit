import Foundation

/// A key's `expires:` date from `secrets.yml`. Orbit only knows what the file says; it never looks
/// inside a value for a date.
public enum KeyExpiry: Equatable, Sendable {
    /// The last day the key works.
    case on(year: Int, month: Int, day: Int)
    /// Written, but not a real YYYY-MM-DD day.
    case unreadable

    public init(_ text: String) {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        let day = parts.count == 3 ? DateComponents(year: parts[0], month: parts[1], day: parts[2]) : DateComponents()
        guard KeyManifestParser.matches(text, "^[0-9]{4}-[0-9]{2}-[0-9]{2}$"),
              day.isValidDate(in: Calendar(identifier: .gregorian)) else {
            self = .unreadable
            return
        }
        self = .on(year: parts[0], month: parts[1], day: parts[2])
    }

    /// The day as written in `secrets.yml`, or "unreadable".
    public var text: String {
        guard case .on(let year, let month, let day) = self else { return "unreadable" }
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// The start of the last day, in the given time zone.
    public func date(timeZone: TimeZone = .current) -> Date? {
        guard case .on(let year, let month, let day) = self else { return nil }
        return Self.calendar(timeZone).date(from: DateComponents(year: year, month: month, day: day))
    }

    /// What to warn about, or nil while the date is further away than `KeyWarning.days`.
    public func warning(now: Date, timeZone: TimeZone = .current) -> KeyWarning? {
        guard let date = date(timeZone: timeZone) else { return .unreadable }
        let calendar = Self.calendar(timeZone)
        let left = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: date).day ?? 0
        if left < 0 { return .expired }
        return left <= KeyWarning.days ? .soon(days: left) : nil
    }

    private static func calendar(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

/// Why a key that has a value still needs a look.
public enum KeyWarning: Equatable, Sendable {
    case expired
    /// Whole days left: 0 = expires today.
    case soon(days: Int)
    /// The date in `secrets.yml` can't be read.
    case unreadable

    /// Warnings start this many days before the date.
    public static let days = 30

    /// Lower is more urgent.
    public var rank: Int {
        switch self {
        case .expired: -1
        case .soon(let days): days
        case .unreadable: Self.days + 1
        }
    }
}

extension KeyRow {
    /// Nil for a key with no value: "missing" already says more.
    public func warning(now: Date, timeZone: TimeZone = .current) -> KeyWarning? {
        status == .missing ? nil : spec.expires?.warning(now: now, timeZone: timeZone)
    }
}
