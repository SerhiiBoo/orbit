import OrbitCore
import SwiftUI

/// The keys of an app that expire soon, have expired, or carry a date nobody can read.
struct KeyWarnings {
    let items: [(row: KeyRow, warning: KeyWarning)]

    init(_ rows: [KeyRow], now: Date = Clock.now) {
        items = rows
            .compactMap { row in row.warning(now: now).map { (row: row, warning: $0) } }
            .sorted { $0.warning.rank < $1.warning.rank }
    }

    var worst: KeyWarning? { items.first?.warning }
    var expired: Int { items.filter { $0.warning == .expired }.count }
    var unreadable: Int { items.filter { $0.warning == .unreadable }.count }
    var soon: Int { items.count - expired - unreadable }

    /// The most urgent kind with its count: "1 expired", "2 expiring", "1 date to fix".
    var short: String {
        if expired > 0 { return "\(expired) expired" }
        if soon > 0 { return "\(soon) expiring" }
        return unreadable == 1 ? "1 date to fix" : "\(unreadable) dates to fix"
    }

    /// "1 key expired", "1 key expires in 12 days", "2 keys expire soon".
    var sentence: String {
        if expired > 0 { return expired == 1 ? "1 key expired" : "\(expired) keys expired" }
        if soon > 1 { return "\(soon) keys expire soon" }
        if case .soon(let days) = worst {
            return "1 key " + (days < 2 ? ExpiryWords.text(.left(days: days)) : "expires in \(days) days")
        }
        return unreadable == 1 ? "1 key date to fix" : "\(unreadable) key dates to fix"
    }

    /// The sentence for a small Overview card: "1 key expiring".
    var flag: String {
        if expired > 0 || soon == 0 { return sentence }
        return soon == 1 ? "1 key expiring" : "\(soon) keys expiring"
    }

    /// One line per key, for hover help.
    var help: String {
        items.map { $0.row.spec.name + " " + KeyWarningWords.help($0.row, $0.warning) }.joined(separator: "\n")
    }
}

enum KeyWarningWords {
    static func text(_ warning: KeyWarning) -> String {
        switch warning {
        case .expired: ExpiryWords.text(.expired)
        case .soon(let days): ExpiryWords.text(.left(days: days))
        case .unreadable: "can't read the date"
        }
    }

    static func color(_ warning: KeyWarning) -> Color {
        warning == .expired ? Theme.alert : Theme.amber
    }

    static func symbol(_ warning: KeyWarning) -> String {
        switch warning {
        case .expired: "exclamationmark.triangle.fill"
        case .soon: "clock.badge.exclamationmark"
        case .unreadable: "calendar.badge.exclamationmark"
        }
    }

    static func help(_ row: KeyRow, _ warning: KeyWarning) -> String {
        guard let date = row.spec.expires?.date() else { return "`expires:` in secrets.yml isn't a YYYY-MM-DD date" }
        let day = date.formatted(.dateTime.day().month(.abbreviated).year())
        return (warning == .expired ? "expired after \(day)" : "expires \(day)") + "; change the date in secrets.yml once it is renewed"
    }
}

/// "⑫ days left" on a key's row: a ring that empties over the last 30 days.
struct KeyCountdown: View {
    private static let size: CGFloat = 26
    private static let mark = size * 0.42
    let row: KeyRow
    let warning: KeyWarning
    /// Shorter words next to a Push button, so the key's name stays whole.
    var compact = false

    var body: some View {
        let color = KeyWarningWords.color(warning)
        HStack(spacing: 6) {
            ZStack {
                ProgressRing(done: done, total: KeyWarning.days, accent: color, size: Self.size, lineWidth: 2.5, showsLabel: false)
                switch warning {
                case .soon(let days): Text("\(days)").font(Theme.rounded(Self.mark, .bold)).foregroundStyle(color)
                case .expired: Image(systemName: "exclamationmark").font(Theme.plain(Self.mark, .bold)).foregroundStyle(color)
                case .unreadable: Image(systemName: "questionmark").font(Theme.plain(Self.mark, .bold)).foregroundStyle(color)
                }
            }
            .padding(1)
            Text(caption).font(Theme.plain(11, .medium)).foregroundStyle(color)
        }
        .fixedSize()
        .help(KeyWarningWords.help(row, warning))
    }

    private var done: Int {
        if case .soon(let days) = warning { return days }
        return warning == .expired ? KeyWarning.days : 0
    }

    private var caption: String {
        switch warning {
        case .soon(0): compact ? "today" : KeyWarningWords.text(warning)
        case .soon(let days): days == 1 ? "day left" : "days left"
        case .unreadable: compact ? "fix date" : KeyWarningWords.text(warning)
        case .expired: KeyWarningWords.text(warning)
        }
    }
}

extension AppModel {
    /// Keys that expire soon or have expired, as one flag.
    func keyExpiryFlags(_ card: Card, now: Date) -> [HeadsUpFlag] {
        let warnings = KeyWarnings(keys.keys(card.id)?.rows ?? [], now: now)
        guard let worst = warnings.worst else { return [] }
        return [HeadsUpFlag(
            id: "keys-expiry", text: warnings.sentence, short: warnings.flag, symbol: KeyWarningWords.symbol(worst),
            color: KeyWarningWords.color(worst), help: warnings.help
        )]
    }
}
