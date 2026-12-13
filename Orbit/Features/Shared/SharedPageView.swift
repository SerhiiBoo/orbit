import AppKit
import OrbitCore
import SwiftUI

/// Services and accounts several apps use: prices (edited here), which apps use each, links, accounts.
struct SharedPageView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: String?
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        if let shared = model.store.shared {
            page(shared)
        } else {
            Text("No shared.md in the cards folder yet.")
                .font(Theme.plain(13)).foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func page(_ shared: Card) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                header(shared)
                columns(shared)
            }
            .padding(.horizontal, 44)
            .padding(.top, 92)
            .padding(.bottom, 40)
            .pageEnter()
            .background(alignment: .topLeading) { glow }
        }
        .scrollIndicators(.never)
        .ignoresSafeArea(.container, edges: .top)
    }

    private func header(_ shared: Card) -> some View {
        let total = model.total.shared
        let priced = total.compactMap(\.perMonth).reduce(0, +)
        let missing = total.filter { $0.perMonth == nil }.count
        let apps = sharingApps(shared)
        let each = apps.isEmpty ? Decimal(0) : priced / Decimal(apps.count)
        return HStack(alignment: .center, spacing: 26) {
            SplitRing(parts: splitParts, total: Money.text(priced, period), suffix: period.words)
                .animation(Motion.settle, value: period)
            VStack(alignment: .leading, spacing: 6) {
                Text(shared.name).font(Theme.rounded(40, .bold))
                Text("Services and accounts your apps share").font(Theme.plain(16)).foregroundStyle(Theme.state)
            }
            Spacer(minLength: 12)
            HStack(alignment: .bottom, spacing: 30) {
                VStack(alignment: .leading, spacing: 4) {
                    IconStack(cards: apps)
                    Text("\(apps.count) \(apps.count == 1 ? "app" : "apps")").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                }
                figure("\(shared.services.count)", shared.services.count == 1 ? "service" : "services")
                if missing > 0 {
                    figure("\(missing)", "without a price", color: Theme.amber)
                }
                figure(Money.text(each, period), "each app, \(period.words)")
                    .animation(Motion.settle, value: period)
            }
            VStack(alignment: .trailing, spacing: 6) {
                PeriodSwitch()
            }
            .padding(.leading, 22)
            .overlay(alignment: .leading) { Rectangle().fill(Theme.hair).frame(width: 1, height: 56) }
        }
    }

    private func figure(_ value: String, _ caption: String, color: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(Theme.rounded(22, .semibold)).foregroundStyle(color).contentTransition(.numericText())
            Text(caption).font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
    }

    /// Apps that use at least one listed shared service, in sidebar order.
    private func sharingApps(_ shared: Card) -> [Card] {
        let ids = Set(shared.services.flatMap(users).map(\.id))
        return model.cards.filter { ids.contains($0.id) }
    }

    /// Each app's share of the priced shared services, for the header ring.
    private var splitParts: [SplitRing.Part] {
        model.total.perApp.compactMap { card, cost in
            let value = cost.shares.compactMap(\.perMonth).reduce(0, +)
            guard value > 0 else { return nil }
            return SplitRing.Part(color: Color(cardAccent: card.accent), value: NSDecimalNumber(decimal: value).doubleValue)
        }
    }

    /// The two biggest sharers' accents light the page from the top corners.
    private var glow: some View {
        let colors = model.total.perApp
            .map { card, cost in (Color(cardAccent: card.accent), cost.shares.compactMap(\.perMonth).reduce(0, +)) }
            .filter { $0.1 > 0 }
            .prefix(2)
            .map(\.0)
        return ZStack(alignment: .topLeading) {
            if let first = colors.first {
                Glow(color: first, radius: 460).offset(x: -360, y: -420)
            }
            if colors.count > 1 {
                Glow(color: colors[1], radius: 380).opacity(0.7).offset(x: 1100, y: -440)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    /// Three columns so the page fits the window without scrolling: services, what each app pays,
    /// then links and accounts.
    private func columns(_ shared: Card) -> some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel(title: "Services")
                ForEach(Array(shared.services.enumerated()), id: \.offset) { index, service in
                    SharedServiceCard(service: service, users: users(service)) { price(service) }
                        .staggerIn(index)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            SharedSplit()
                .frame(width: 360, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 32) {
                links(shared)
                accounts(shared)
            }
            .frame(width: 340, alignment: .topLeading)
        }
    }

    private func users(_ service: ServiceLine) -> [Card] {
        model.cards.filter { card in service.sharedID.map(card.shared.contains) ?? false }
    }

    @ViewBuilder
    private func price(_ service: ServiceLine) -> some View {
        if editing == service.name {
            PriceField(price: service.price) { price in
                editing = nil
                if price != service.price { Task { await model.edit(OrbitFiles.sharedID, .setPrice(service: service.name, price)) } }
            } onCancel: {
                editing = nil
            }
        } else {
            Button { editing = service.name } label: {
                PriceLabel(perMonth: service.price.perMonth, set: service.price)
            }
            .buttonStyle(.pointer)
            .help("Set the price")
        }
    }

    private func links(_ shared: Card) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title: "Links")
            LinkRows(links: shared.links, columns: 1).padding(.horizontal, -6)
        }
    }

    private func accounts(_ shared: Card) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(title: "Accounts")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(shared.accounts.enumerated()), id: \.offset) { index, account in
                    if index > 0 { Rectangle().fill(Theme.hair).frame(height: 1) }
                    HStack(spacing: 10) {
                        Text(account.kind).font(Theme.plain(12)).foregroundStyle(Theme.faint)
                        Spacer()
                        Text(account.value).font(.system(size: 13, design: .monospaced)).foregroundStyle(Theme.strong)
                            .lineLimit(1).textSelection(.enabled)
                    }
                    .padding(.vertical, 11)
                }
            }
            .padding(.horizontal, 16)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.tileFill))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.tileStroke))
        }
    }
}
