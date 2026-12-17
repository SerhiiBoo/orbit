import OrbitCore
import SwiftUI

/// What the Cost history page counts for one app filter. The page and the share image both read it,
/// so the image always shows the page's figures.
struct HistoryData {
    /// Every app, as its costs popover counts it.
    let lines: [HistoryLine]
    /// The picked app; nil for all apps.
    let app: HistoryLine?
    /// Nil when nothing has a start month yet.
    let totals: HistoryTotals?
    /// The split: apps, or the picked app's services.
    let split: [HistoryLine]

    @MainActor
    init(model: AppModel, appID: String?, now: Month = .current()) {
        let lines = Self.lines(model)
        let app = lines.first { $0.id == appID }
        let shown = app.map { [$0] } ?? lines
        let unassigned = app == nil ? Self.unassigned(model) : [:]
        self.lines = lines
        self.app = app
        split = app.map { Self.serviceLines($0, model: model) } ?? lines
        totals = (shown.compactMap(\.first) + unassigned.keys).min().map { first in
            HistoryTotals(lines: shown, unassigned: unassigned, first: first, now: now)
        }
    }

    /// Each app as its costs popover counts it: own services plus its part of the shared ones.
    @MainActor
    private static func lines(_ model: AppModel) -> [HistoryLine] {
        model.histories.compactMap { history in
            guard let card = model.card(history.cardID) else { return nil }
            return HistoryLine(id: card.id, name: card.name, color: Color(cardAccent: card.accent), months: history.months)
        }
    }

    /// Shared costs in months when no app was active, so the totals still count every shared service once.
    @MainActor
    private static func unassigned(_ model: AppModel) -> [Month: Decimal] {
        var left = model.sharedHistory.months
        for history in model.histories {
            for service in history.services where service.sharedID != nil {
                for (month, amount) in service.amounts { left[month, default: 0] -= amount }
            }
        }
        // Split shares (25 / 3) leave tiny leftovers, so round to cents before dropping empty months.
        return left.mapValues(cents).filter { $0.value != 0 }
    }

    /// One app's services, each a shade of the app's colour, for the "By service" split.
    @MainActor
    private static func serviceLines(_ app: HistoryLine, model: AppModel) -> [HistoryLine] {
        let services = model.histories.first { $0.cardID == app.id }?.services
            .filter { $0.total != 0 }.sorted { $0.total > $1.total } ?? []
        return services.enumerated().map { index, service in
            HistoryLine(
                id: "\(index)-\(service.name)", name: service.name,
                color: app.color.opacity(max(0.3, 1 - 0.2 * Double(index))), months: service.amounts
            )
        }
    }

    static func cents(_ value: Decimal) -> Decimal {
        var value = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 2, .plain)
        return rounded
    }
}

/// Months the chart shows. View state only, never written to cards.
enum HistoryRange: CaseIterable, Hashable {
    case lastTwelve, thisYear, lastYear, all

    /// "12 months", "2026", "2025", "All".
    func title(_ now: Month) -> String {
        switch self {
        case .lastTwelve: "12 months"
        case .thisYear: String(now.year)
        case .lastYear: String(now.year - 1)
        case .all: "All"
        }
    }
}

/// All lines added up per month, from the first month with a cost through now.
struct HistoryTotals {
    let first: Month
    let now: Month
    private let byMonth: [Month: Decimal]

    init(lines: [HistoryLine], unassigned: [Month: Decimal], first: Month, now: Month) {
        self.first = first
        self.now = now
        byMonth = Dictionary(uniqueKeysWithValues: first.months(to: now).map { month in
            (month, lines.reduce(unassigned[month] ?? 0) { $0 + $1.amount(month) })
        })
    }

    func amount(_ month: Month) -> Decimal { byMonth[month] ?? 0 }

    func sum(_ range: ClosedRange<Month>) -> Decimal {
        byMonth.filter { range.contains($0.key) }.values.reduce(0, +)
    }

    func sum(_ months: [Month]) -> Decimal {
        months.reduce(0) { $0 + amount($1) }
    }

    /// The range's months, from the first cost on; always two at least, so the line can draw.
    func months(_ range: HistoryRange) -> [Month] {
        let january = now.adding(1 - now.month)
        let (start, end): (Month, Month) = switch range {
        case .lastTwelve: (now.adding(-11), now)
        case .thisYear: (january, now)
        case .lastYear: (january.adding(-12), january.adding(-1))
        case .all: (first, now)
        }
        return min(max(start, first), end.adding(-1)).months(to: end)
    }

    /// The latest of these months with any spending, else the last of them.
    func latestSpent(in months: [Month]) -> Month {
        months.last { amount($0) > 0 } ?? months.last ?? now
    }
}

extension Month {
    private static let longNames = [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December",
    ]

    /// "November 2026".
    var longWords: String { "\(Self.longNames[month - 1]) \(year)" }
}
