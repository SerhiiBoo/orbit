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

/// "$1.65", or "set price" in amber when the price is unknown.
struct PriceLabel: View {
    let perMonth: Decimal?

    var body: some View {
        if let perMonth {
            Text(Money.text(perMonth)).font(Theme.rounded(13, .semibold))
        } else {
            Text("set price").font(Theme.plain(12, .semibold)).foregroundStyle(Theme.amber)
        }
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
