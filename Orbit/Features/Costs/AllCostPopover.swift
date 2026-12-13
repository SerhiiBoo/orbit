import OrbitCore
import SwiftUI

/// Every app's costs: shared services once, then each app's own services.
struct AllCostPopover: View {
    @Environment(AppModel.self) private var model
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        let total = model.total
        let priced = total.shared.filter { $0.perMonth != nil }
        let unpriced = total.shared.filter { $0.perMonth == nil }
        let ownPerApp = total.perApp.map { card, cost in (card, cost.own.compactMap(\.perMonth).reduce(0, +), cost) }
        let largest = max((priced.compactMap(\.perMonth) + ownPerApp.map(\.1)).max() ?? 0, 0.01)
        PopoverContent(width: 360) {
            HStack(alignment: .firstTextBaseline) {
                Text("All apps").font(Theme.plain(16, .semibold))
                Spacer()
                Text(Money.text(total.perMonth, period)).font(Theme.rounded(20, .bold))
                    .contentTransition(.numericText())
                Text(period.suffix).font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
            .animation(Motion.settle, value: period)
            HStack {
                Spacer()
                PeriodSwitch()
            }
            .padding(.top, 6)
            if total.missing > 0 {
                Text("\(total.missing) \(total.missing == 1 ? "service has" : "services have") no price yet")
                    .font(Theme.plain(11)).foregroundStyle(Theme.amber).padding(.top, 2)
            }
            if !total.shared.isEmpty {
                CostSectionTitle(title: "Shared")
                ForEach(Array(priced.enumerated()), id: \.offset) { _, item in
                    bar(item.name, value: item.perMonth ?? 0, largest: largest, color: Color(hex: 0xA0A8B8),
                        label: item.perMonth.map { Money.text($0, period) + " " + period.suffix }, detail: sharedDetail(item))
                }
                if !unpriced.isEmpty {
                    bar(unpriced.map(\.name).joined(separator: " · "), value: 0, largest: largest, color: .gray,
                        label: nil, detail: "\(unpriced.count) without a price")
                }
            }
            CostSectionTitle(title: "Own, per app")
            ForEach(Array(ownPerApp.enumerated()), id: \.offset) { _, entry in
                let (card, own, cost) = entry
                let missing = cost.own.filter { $0.perMonth == nil }.count
                bar(card.name, value: own, largest: largest, color: Color(cardAccent: card.accent),
                    label: ownLabel(card, own: own, missing: missing),
                    detail: card.services.isEmpty ? "no services" : "\(missing) without a price")
                    .opacity(card.status == .resting ? 0.55 : 1)
            }
        }
    }

    /// "$99 / yr · 5 apps".
    private func sharedDetail(_ item: CostItem) -> String {
        [Money.label(item.price), item.note].compactMap { $0 }.joined(separator: " · ")
    }

    /// The app's own monthly sum; "set price" when nothing is priced yet but something is missing.
    private func ownLabel(_ card: Card, own: Decimal, missing: Int) -> String? {
        if own == 0, missing > 0 { return nil }
        if card.services.isEmpty { return "—" }
        return Money.text(own, period) + " " + period.suffix
    }

    private func bar(_ name: String, value: Decimal, largest: Decimal, color: Color, label: String?, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name).font(Theme.plain(12.5, .medium)).lineLimit(1)
                Spacer()
                if let label {
                    Text(label).font(Theme.rounded(12, .semibold))
                } else {
                    Text("set price").font(Theme.rounded(12, .semibold)).foregroundStyle(Theme.amber)
                }
            }
            GeometryReader { geometry in
                let part = CGFloat(NSDecimalNumber(decimal: value / largest).doubleValue)
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.ink.opacity(0.06))
                    Capsule().fill(color).frame(width: geometry.size.width * min(max(part, 0), 1))
                }
            }
            .frame(height: 4)
            Text(detail).font(Theme.plain(10)).foregroundStyle(Theme.faint)
        }
        .padding(.vertical, 4)
    }
}
