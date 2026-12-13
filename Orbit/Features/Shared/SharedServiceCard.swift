import OrbitCore
import SwiftUI

/// A shared service as a card: icon, name, purpose, price, and the apps that use it with each one's share.
struct SharedServiceCard<Price: View>: View {
    let service: ServiceLine
    let users: [Card]
    @ViewBuilder let price: Price
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Monogram(name: service.name, size: 38)
                VStack(alignment: .leading, spacing: 3) {
                    Text(service.name).font(Theme.plain(15, .semibold)).lineLimit(1)
                    Text(service.purpose).font(Theme.plain(12)).foregroundStyle(Theme.sub).lineLimit(2)
                }
                Spacer(minLength: 8)
                price
            }
            Rectangle().fill(Theme.hair).frame(height: 1)
            HStack(spacing: 6) {
                if users.isEmpty {
                    Text("No app uses it yet").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                }
                ForEach(Array(users.enumerated()), id: \.offset) { _, card in
                    AppChip(card: card)
                }
                Spacer(minLength: 0)
                if let each = share {
                    Text("\(Money.text(each, period)) each").font(Theme.rounded(11, .semibold)).foregroundStyle(Theme.faint)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20).fill(
                LinearGradient(colors: [tint.opacity(0.16), tint.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
        )
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(tint.opacity(0.18)))
        .hoverLift(accent: tint, cornerRadius: 20, scale: 1.006)
    }

    /// The service's own colour, the same as its icon tile.
    private var tint: Color { Monogram.style(for: service.name).color }

    private var share: Decimal? {
        guard users.count > 1, let perMonth = service.price.perMonth else { return nil }
        return perMonth / Decimal(users.count)
    }
}

/// An app's name with its accent dot; a click opens the app.
struct AppChip: View {
    @Environment(AppModel.self) private var model
    let card: Card

    var body: some View {
        Button { model.route = .app(card.id) } label: {
            HStack(spacing: 5) {
                AppIconView(card: card, size: 18)
                Text(card.name).font(Theme.plain(11, .medium)).foregroundStyle(Theme.strong).lineLimit(1)
            }
            .padding(.leading, 4).padding(.trailing, 9).padding(.vertical, 3)
            .background(Capsule().fill(Theme.ink.opacity(0.06)))
        }
        .buttonStyle(.pointer)
    }
}

/// App icons overlapping a little, each with a dark rim so they stay apart.
struct IconStack: View {
    let cards: [Card]
    var size: CGFloat = 30

    var body: some View {
        HStack(spacing: -size * 0.3) {
            ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                AppIconView(card: card, size: size)
                    .background(Circle().fill(Color.black.opacity(0.35)).frame(width: size * 0.9, height: size * 0.9))
                    .zIndex(Double(cards.count - index))
                    .help(card.name)
                    .staggerIn(index, step: 0.04, rise: 0, grow: 0.7)
            }
        }
    }
}

/// What each app pays of the shared services, as a bar in its accent.
struct SharedSplit: View {
    @Environment(AppModel.self) private var model
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        let rows = model.total.perApp
            .map { card, cost in (card, cost.shares.compactMap(\.perMonth).reduce(0, +), cost.shares.count) }
            .filter { $0.2 > 0 }
            .sorted { $0.1 > $1.1 }
        let largest = max(rows.map(\.1).max() ?? 0, 0.01)
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(title: "Per app")
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    let (card, value, count) = row
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            AppIconView(card: card, size: 26)
                            Text(card.name).font(Theme.plain(13, .semibold))
                            Text("\(count) \(count == 1 ? "service" : "services")").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                            Spacer()
                            Text(Money.text(value, period) + " " + period.suffix).font(Theme.rounded(13, .semibold))
                                .contentTransition(.numericText())
                        }
                        GeometryReader { geometry in
                            let part = CGFloat(NSDecimalNumber(decimal: value / largest).doubleValue)
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.ink.opacity(0.06))
                                Capsule().fill(Color(cardAccent: card.accent)).frame(width: geometry.size.width * min(max(part, 0), 1))
                            }
                        }
                        .frame(height: 5)
                    }
                    .staggerIn(index)
                }
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 20).fill(Theme.tileFill))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.tileStroke))
            .animation(Motion.settle, value: period)
        }
    }
}
