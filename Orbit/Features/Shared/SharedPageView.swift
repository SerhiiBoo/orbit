import AppKit
import OrbitCore
import SwiftUI

/// Services and accounts several apps use: prices (edited here), which apps use each, links, accounts.
struct SharedPageView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: String?
    @State private var billing: String?
    @State private var renaming: String?
    @State private var hovered: String?
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        if let shared = model.store.shared {
            page(shared).onAppear { openDraft(shared) }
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
        .scrollBounceBehavior(.basedOnSize)
        // Sits in the toolbar row next to search, without a glass capsule of its own.
        .toolbar {
            ToolbarItem(placement: .primaryAction) { PeriodSwitch() }
                .sharedBackgroundVisibility(.hidden)
        }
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
                figure("\(shared.services.count)", shared.services.count == 1 ? "service" : "services")
                if missing > 0 {
                    figure("\(missing)", "without a price", color: Theme.amber)
                }
                figure(Money.text(each, period), "each app, \(period.words)")
                    .animation(Motion.settle, value: period)
            }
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
                    SharedServiceCard(service: service, users: users(service), nameField: nameField(service)) { price(service) }
                        .onHover { inside in
                            if inside {
                                hovered = service.name
                            } else if hovered == service.name {
                                hovered = nil
                            }
                        }
                        .contextMenu { serviceMenu(service) }
                        .staggerIn(index)
                }
                AddSharedService(shared: shared)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            SharedSplit()
                .frame(width: 360, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 32) {
                links(shared)
                accounts(shared)
                if !shared.skipped.isEmpty { SkippedNote(lines: shared.skipped) }
            }
            .frame(width: 340, alignment: .topLeading)
        }
    }

    private func users(_ service: ServiceLine) -> [Card] {
        model.cards.filter { card in service.sharedID.map(card.shared.contains) ?? false }
    }

    /// Price, "+ bill" (logged to `shared.log` by the shared id) and amber "set start" when the line has no start.
    @ViewBuilder
    private func price(_ service: ServiceLine) -> some View {
        if editing == service.name {
            PriceField(price: service.price, monthPrefix: service.start == nil ? "started" : "from") { price, from in
                editing = nil
                if price != service.price {
                    Task { await model.edit(OrbitFiles.sharedID, .changePrice(service: service.name, price, from: from)) }
                }
            } onCancel: {
                editing = nil
            }
        } else if let id = service.sharedID, billing == service.name {
            BillField { amount, month in
                billing = nil
                Task { await model.logBill(OrbitFiles.sharedID, Bill(month: month, key: id, amount: amount)) }
            } onCancel: {
                billing = nil
            }
        } else {
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 6) {
                    if service.sharedID != nil {
                        BillChip(shown: showsBill(service)) { billing = service.name }
                    }
                    Button { editing = service.name } label: {
                        PriceLabel(perMonth: service.price.perMonth, set: service.price)
                    }
                    .buttonStyle(.pointer)
                    .help("Set the price")
                }
                if service.start == nil {
                    SetStartMenu { month in
                        Task { await model.edit(OrbitFiles.sharedID, .setStart(service: service.name, month)) }
                    }
                }
            }
        }
    }

    private func nameField(_ service: ServiceLine) -> ServiceNameField? {
        guard renaming == service.name else { return nil }
        return ServiceNameField(name: service.name, cardID: OrbitFiles.sharedID) { renaming = nil }
    }

    /// `-route shared/rename` opens the first service's name field.
    private func openDraft(_ shared: Card) {
        #if DEBUG
        guard LaunchOptions.current.route == "shared/rename" else { return }
        renaming = shared.services.first?.name
        #endif
    }

    @ViewBuilder
    private func serviceMenu(_ service: ServiceLine) -> some View {
        Button("Rename") {
            editing = nil
            billing = nil
            renaming = service.name
        }
        if let id = service.sharedID {
            Button("+ bill") { billing = service.name }
            Menu("Used by") {
                ForEach(model.cards, id: \.id) { card in
                    let uses = card.shared.contains(id)
                    Button {
                        Task { await model.edit(card.id, .setShared(id: id, uses: !uses)) }
                    } label: {
                        if uses {
                            Label(card.name, systemImage: "checkmark")
                        } else {
                            Text(card.name)
                        }
                    }
                }
            }
        }
        if service.stopped == nil {
            Menu("Stopped") {
                MonthMenuItems { month in
                    Task { await model.edit(OrbitFiles.sharedID, .stopService(service: service.name, month)) }
                }
            }
        }
    }

    /// "+ bill" shows on hover, and always once the service has a bill.
    private func showsBill(_ service: ServiceLine) -> Bool {
        guard let id = service.sharedID else { return false }
        return hovered == service.name || (model.store.bills[OrbitFiles.sharedID]?.contains { $0.key == id } ?? false)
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
