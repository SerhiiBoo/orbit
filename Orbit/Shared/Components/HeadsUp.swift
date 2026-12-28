import OrbitCore
import SwiftUI

/// Something about an app worth a look before it bites: a phone build about to stop opening,
/// or work on develop not on main yet.
struct HeadsUpFlag: Identifiable, Equatable {
    let id: String
    let text: String
    /// The text on a small Overview card, where the device name is left to the hover help.
    let short: String
    let symbol: String
    let color: Color
    let help: String
}

extension AppModel {
    func headsUp(_ card: Card, now: Date = Clock.now) -> [HeadsUpFlag] {
        // Expired before expiring: a small Overview card may only have room for the first flag.
        let dated = keyExpiryFlags(card, now: now) + expiryFlags(card, now: now)
        return keyFlags(card) + dated.filter { $0.color == Theme.alert } + dated.filter { $0.color != Theme.alert } + shipFlags(card)
    }

    /// Keys from the app's secrets.yml that have no value yet.
    private func keyFlags(_ card: Card) -> [HeadsUpFlag] {
        guard let missing = keys.keys(card.id)?.missing, missing > 0 else { return [] }
        let text = missing == 1 ? "1 key missing" : "\(missing) keys missing"
        return [HeadsUpFlag(id: "keys", text: text, short: text, symbol: "key.fill", color: Theme.alert,
                            help: "Add them in the app's Keys")]
    }

    private func expiryFlags(_ card: Card, now: Date) -> [HeadsUpFlag] {
        let installs = installs(card)
        return card.devices.compactMap { device in
            guard let install = installs[device],
                  let status = BuildExpiry.status(device: device, install: install, now: now) else { return nil }
            let help = "\(install.version) (\(install.build)) was installed from Xcode on "
                + install.date.formatted(.dateTime.day().month(.abbreviated))
                + ". Free-team builds stop opening after \(BuildExpiry.freeTeamDays) days."
            guard ExpiryWords.isUrgent(status) else { return nil }
            return HeadsUpFlag(
                id: "expiry-" + device, text: "\(device) build \(ExpiryWords.text(status))", short: "build " + ExpiryWords.text(status),
                symbol: status == .expired ? "exclamationmark.triangle.fill" : "clock.badge.exclamationmark",
                color: ExpiryWords.color(status), help: help
            )
        }
    }

    private func shipFlags(_ card: Card) -> [HeadsUpFlag] {
        guard let repo = repo(card.id), let count = repo.unshipped, count > 0 else { return [] }
        return [HeadsUpFlag(id: "ship", text: "\(count) to ship", short: "\(count) to ship", symbol: "shippingbox",
                            color: Theme.sub, help: RepoWords.help(repo))]
    }
}

enum ExpiryWords {
    static func text(_ status: BuildExpiry.Status) -> String {
        switch status {
        case .expired: "expired"
        case .left(0): "expires today"
        case .left(1): "expires tomorrow"
        case .left(let days): "\(days) days left"
        }
    }

    static func color(_ status: BuildExpiry.Status) -> Color {
        switch status {
        case .expired: Theme.alert
        case .left(let days) where days <= 1: Theme.amber
        case .left: Theme.faint
        }
    }

    /// Expired, or stops opening today or tomorrow.
    static func isUrgent(_ status: BuildExpiry.Status) -> Bool {
        if case .left(let days) = status { return days <= 1 }
        return true
    }
}

enum RepoWords {
    /// "3 commits on develop not on main · 2 files not committed · 1 commit not pushed".
    static func help(_ repo: RepoInfo) -> String {
        var parts: [String] = []
        if let count = repo.unshipped, count > 0, let release = repo.releaseBranch {
            parts.append("\(commits(count)) on develop not on \(release)")
        }
        if let count = repo.uncommitted, count > 0 { parts.append("\(count) \(count == 1 ? "file" : "files") not committed") }
        if let count = repo.unpushed, count > 0 { parts.append("\(commits(count)) not pushed") }
        return parts.joined(separator: " · ")
    }

    private static func commits(_ count: Int) -> String {
        "\(count) \(count == 1 ? "commit" : "commits")"
    }
}

/// The flags in one line, small; each says more on hover.
struct HeadsUpLine: View {
    let flags: [HeadsUpFlag]
    var size: CGFloat = 11
    var short = false

    var body: some View {
        HStack(spacing: 10) {
            ForEach(flags) { flag in
                HStack(spacing: 4) {
                    Image(systemName: flag.symbol)
                    Text(short ? flag.short : flag.text).lineLimit(1)
                }
                .font(Theme.plain(size, .medium))
                .foregroundStyle(flag.color)
                .fixedSize()
                .help(flag.help)
            }
        }
    }
}
