import OrbitCore
import SwiftUI

/// One app's spending month by month as the page shows it: the app's own services, or the shared
/// services counted once, so the lines add up to the total.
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
}

/// The selected month split by app: one segmented capsule, then each app and its amount.
struct MonthSplit: View {
    let lines: [HistoryLine]
    let month: Month

    private static let gap: CGFloat = 3

    var body: some View {
        let rows = lines.map { ($0, $0.amount(month)) }.sorted { $0.1 > $1.1 }
        let total = rows.reduce(Decimal(0)) { $0 + $1.1 }
        let spent = rows.filter { $0.1 > 0 }
        VStack(alignment: .leading, spacing: 12) {
            Text("By app").font(Theme.plain(12, .semibold)).foregroundStyle(Theme.sub)
            GeometryReader { geo in
                let room = geo.size.width - Self.gap * CGFloat(max(0, spent.count - 1))
                HStack(spacing: Self.gap) {
                    ForEach(spent, id: \.0.id) { line, amount in
                        Capsule().fill(line.color)
                            .frame(width: max(6, room * share(amount, of: total)))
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
        .padding(.top, 6)
        .animation(Motion.settle, value: month)
    }

    private func share(_ amount: Decimal, of total: Decimal) -> CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(NSDecimalNumber(decimal: amount / total).doubleValue)
    }
}
