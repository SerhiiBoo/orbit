import OrbitCore
import SwiftUI

/// The figures one share image shows, taken from the page as it is filtered: app, range, Month or Total, month.
struct CostShareContent: Sendable {
    struct Row: Sendable, Identifiable {
        let id: String
        let name: String
        let color: Color
        let amount: Decimal
    }

    struct Point: Sendable {
        let month: Month
        let amount: Decimal
    }

    /// The app's name, or "All apps".
    let title: String
    /// The picked app's colour; nil for all apps.
    let accent: Color?
    /// "Oct 2025 – Dec 2026", or "December 2026" for one month.
    let period: String
    let isMonth: Bool
    let total: Decimal
    /// Per month over the range; only for a total.
    let average: Decimal?
    let chart: [Point]
    /// The month a one-month image marks on the line.
    let highlight: Month?
    /// "By app" or "By service".
    let splitTitle: String
    let rows: [Row]

    private static let maxRows = 6

    init(data: HistoryData, totals: HistoryTotals, months: [Month], mode: SplitMode, month: Month) {
        let counted = mode == .month ? [month] : months
        title = data.app?.name ?? "All apps"
        accent = data.app?.color
        isMonth = mode == .month
        period = mode == .month ? month.longWords : Self.span(months)
        total = totals.sum(counted)
        let spent = months.drop { totals.amount($0) == 0 }
        average = mode == .total && !spent.isEmpty ? total / Decimal(spent.count) : nil
        chart = months.map { Point(month: $0, amount: totals.amount($0)) }
        highlight = mode == .month ? month : nil
        splitTitle = data.app == nil ? "By app" : "By service"
        rows = Self.rows(data.split, months: counted, total: total)
    }

    /// The biggest parts, the rest folded into "N more". Shared costs from months with no active app
    /// get their own row, so the rows add up to the total.
    private static func rows(_ lines: [HistoryLine], months: [Month], total: Decimal) -> [Row] {
        let all = lines.map { Row(id: $0.id, name: $0.name, color: $0.color, amount: $0.sum(months)) }
            .filter { $0.amount > 0 }
            .sorted { $0.amount > $1.amount }
        var rows = Array(all.prefix(maxRows))
        if all.count > maxRows {
            rows.removeLast()
            let rest = all.dropFirst(maxRows - 1)
            rows.append(Row(id: "more", name: "\(rest.count) more", color: .white.opacity(0.25), amount: rest.reduce(0) { $0 + $1.amount }))
        }
        let left = HistoryData.cents(total - all.reduce(0) { $0 + $1.amount })
        if left > 0 {
            rows.append(Row(id: "shared", name: "Shared, no active app", color: .white.opacity(0.18), amount: left))
        }
        return rows
    }

    /// "Oct 2025 – Dec 2026", or "Jan – Dec 2026" within one year.
    private static func span(_ months: [Month]) -> String {
        guard let first = months.first, let last = months.last else { return "" }
        if first == last { return last.longWords }
        return first.year == last.year ? "\(first.shortName) – \(last.words)" : "\(first.words) – \(last.words)"
    }

    /// "Orbit costs · Vivi · Oct 2025 – Dec 2026".
    var shareTitle: String { "Orbit costs · \(title) · \(period)" }
}
