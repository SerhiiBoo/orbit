import OrbitCore
import SwiftUI

/// One app's spending month by month as the page shows it: own services plus its part of the shared ones.
struct HistoryLine: Identifiable {
    let id: String
    let name: String
    let color: Color
    let months: [Month: Decimal]

    var first: Month? { months.keys.min() }
    var total: Decimal { months.values.reduce(0, +) }

    func amount(_ month: Month) -> Decimal { months[month] ?? 0 }

    func sum(_ range: ClosedRange<Month>) -> Decimal {
        months.filter { range.contains($0.key) }.values.reduce(0, +)
    }

    func sum(_ list: [Month]) -> Decimal {
        list.reduce(0) { $0 + amount($1) }
    }
}

/// What the split adds up: the selected month, or every month of the chart's range. View state only.
enum SplitMode: CaseIterable, Hashable {
    case month, total

    var title: String {
        switch self {
        case .month: "Month"
        case .total: "Total"
        }
    }
}

/// The split by app (or by one app's services): one segmented capsule, then each line and its amount.
struct MonthSplit: View {
    let title: String
    let lines: [HistoryLine]
    /// The months added up: one for the selected month, the chart's range for a total.
    let months: [Month]
    @Binding var mode: SplitMode

    private static let gap: CGFloat = 3
    private static let minSegment: CGFloat = 6

    var body: some View {
        let rows = lines.map { ($0, $0.sum(months)) }.sorted { $0.1 > $1.1 }
        let total = rows.reduce(Decimal(0)) { $0 + $1.1 }
        let spent = rows.filter { $0.1 > 0 }
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(Theme.plain(12, .semibold)).foregroundStyle(Theme.sub)
                Spacer()
                CapsuleSwitch(options: SplitMode.allCases, selection: $mode) { $0.title }
                    .accessibilityLabel("Split")
            }
            GeometryReader { geo in
                // Every segment gets the minimum first, so small ones never push the bar past its width.
                let room = geo.size.width - Self.gap * CGFloat(max(0, spent.count - 1))
                    - Self.minSegment * CGFloat(spent.count)
                HStack(spacing: Self.gap) {
                    ForEach(spent, id: \.0.id) { line, amount in
                        Capsule().fill(line.color)
                            .frame(width: Self.minSegment + max(0, room) * share(amount, of: total))
                    }
                }
            }
            .frame(height: 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(rows, id: \.0.id) { line, amount in
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 3).fill(line.color).frame(width: 10, height: 10)
                            Text(line.name).font(Theme.plain(13, .medium)).lineLimit(1)
                            Spacer()
                            Text(Money.text(amount)).font(Theme.rounded(13, .semibold))
                                .foregroundStyle(amount == 0 ? Theme.faint : Theme.text)
                                .contentTransition(.numericText())
                        }
                    }
                }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
        }
        .animation(Motion.settle, value: months)
    }

    private func share(_ amount: Decimal, of total: Decimal) -> CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(NSDecimalNumber(decimal: amount / total).doubleValue)
    }
}
