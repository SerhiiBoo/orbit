import OrbitCore
import SwiftUI

extension AppModel {
    /// Yearly services of this app about to renew, its shared ones included.
    func renewals(_ card: Card) -> [Renewal] {
        let shared = (store.shared?.services ?? []).filter { $0.sharedID.map(card.shared.contains) ?? false }
        return Renewal.upcoming(card.services + shared, now: Month.current(Clock.now))
    }

    /// Every app's yearly services about to renew, resting apps too; a shared service counts once.
    var renewals: [Renewal] {
        Renewal.upcoming(cards.flatMap(\.services) + (store.shared?.services ?? []), now: Month.current(Clock.now))
    }
}

/// "Apple Developer Program renews next month · $99", grey: it only needs to be known, not acted on.
struct RenewalLine: View {
    let renewal: Renewal
    var size: CGFloat = 12

    var body: some View {
        let thisMonth = renewal.month == Month.current(Clock.now)
        HStack(spacing: 5) {
            Image(systemName: "calendar")
            Text("\(renewal.name) renews \(thisMonth ? "this month" : "next month") · \(Money.text(renewal.amount))").lineLimit(1)
        }
        .font(Theme.plain(size, .medium))
        .foregroundStyle(Theme.sub)
    }
}
