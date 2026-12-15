import OrbitCore
import SwiftUI

/// A service with its icon, what it is for, and a trailing price (or a price field).
struct CostRow<Trailing: View>: View {
    let name: String
    let detail: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            Monogram(name: name, size: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(Theme.plain(13, .medium)).lineLimit(1)
                if !detail.isEmpty {
                    Text(detail).font(Theme.plain(10.5)).foregroundStyle(Theme.faint).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.vertical, 5)
    }
}

/// "$0.67 / mo" in the chosen period, with "$8 / yr as set" under it when the price was set in
/// the other period; "set price" in amber when the price is unknown.
struct PriceLabel: View {
    let perMonth: Decimal?
    /// The price as written on the card, for the "as set" line.
    var set: Price?
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        if let perMonth {
            VStack(alignment: .trailing, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(Money.text(perMonth, period)).font(Theme.rounded(13, .semibold))
                        .contentTransition(.numericText())
                    Text(period.suffix).font(Theme.plain(10)).foregroundStyle(Theme.faint)
                }
                if let set, let note = Money.asSet(set, shown: period) {
                    Text(note).font(Theme.plain(10)).foregroundStyle(Theme.faint)
                }
            }
            .animation(Motion.settle, value: period)
        } else {
            Text("set price").font(Theme.plain(12, .semibold)).foregroundStyle(Theme.amber)
        }
    }
}

/// A row's price with "$X so far" under it.
struct SoFarLabel<Content: View>: View {
    let total: Decimal
    @ViewBuilder let price: Content

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            price
            Text("\(Money.text(total)) so far").font(Theme.plain(10)).foregroundStyle(Theme.faint)
        }
    }
}

/// "+ bill": logs what a metered service really charged in a month.
struct BillChip: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "plus")
                Text("bill")
            }
            .font(Theme.plain(10.5, .semibold)).foregroundStyle(Theme.sub)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Capsule().stroke(Theme.ink.opacity(0.18)))
            .contentShape(Capsule())
        }
        .buttonStyle(.pointer)
        .help("Log a bill")
    }
}

/// Small uppercase section title inside the cost popovers.
struct CostSectionTitle: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack {
            Text(title.uppercased()).font(Theme.plain(10, .bold)).tracking(1.4).foregroundStyle(Theme.faint)
            Spacer()
            if let trailing { Text(trailing).font(Theme.plain(11)).foregroundStyle(Theme.faint) }
        }
        .padding(.top, 14).padding(.bottom, 6)
    }
}
