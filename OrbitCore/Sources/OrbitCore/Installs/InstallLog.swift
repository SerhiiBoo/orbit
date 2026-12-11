import Foundation

public struct DeviceInstall: Sendable, Equatable {
    public var device: String
    public var version: String
    public var build: String
    public var channel: String
    public var date: Date

    public init(device: String, version: String, build: String, channel: String, date: Date) {
        self.device = device
        self.version = version
        self.build = build
        self.channel = channel
        self.date = date
    }
}

/// `installs/<id>.log`, tab-separated lines written by each project's deploy tools:
/// `2026-12-01T10:02  iPhone Air  0.94.1  212  testflight`.
public enum InstallLog {
    /// The newest install per device, for the devices the card lists.
    public static func latest(folder: URL, cardID: String, devices: [String]) -> [String: DeviceInstall] {
        let url = folder.appending(path: OrbitFiles.installsFolder).appending(path: cardID + ".log")
        guard let text = try? CoordinatedFile.read(url) else { return [:] }
        var result: [String: DeviceInstall] = [:]
        for line in text.components(separatedBy: .newlines) {
            guard let install = parse(line), devices.contains(install.device) else { continue }
            // Later lines win a tie: the file is append-only.
            if let current = result[install.device], current.date > install.date { continue }
            result[install.device] = install
        }
        return result
    }

    static func parse(_ line: String) -> DeviceInstall? {
        let fields = line.components(separatedBy: "\t").map { $0.trimmingCharacters(in: .whitespaces) }
        guard fields.count >= 5, let date = date(fields[0]) else { return nil }
        return DeviceInstall(device: fields[1], version: fields[2], build: fields[3], channel: fields[4], date: date)
    }

    /// `yyyy-MM-ddTHH:mm[:ss]`, in UTC as the deploy tools write it (`date -u +%FT%T`).
    static func date(_ text: String) -> Date? {
        let halves = text.split(separator: "T")
        guard halves.count == 2 else { return nil }
        let day = halves[0].split(separator: "-").compactMap { Int($0) }
        let time = halves[1].split(separator: ":").compactMap { Int($0) }
        guard day.count == 3, time.count >= 2 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar.date(from: DateComponents(
            year: day[0], month: day[1], day: day[2],
            hour: time[0], minute: time[1], second: time.count > 2 ? time[2] : 0
        ))
    }
}
