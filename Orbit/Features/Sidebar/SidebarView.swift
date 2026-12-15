import OrbitCore
import SwiftUI

/// Native sidebar: Overview, Shared, Cost history, then active and resting apps, and the monthly total at the bottom.
struct SidebarView: View {
    @Environment(AppModel.self) private var model
    /// The selected look slides from row to row.
    @Namespace private var selectionSpace

    var body: some View {
        let cards = model.sidebarCards
        // No List selection: the system draws it in blue; Orbit draws its own in the app's colour.
        List {
            SidebarRow(selected: current == .overview, accent: Theme.ink, space: selectionSpace) {
                pageRow("Overview", icon: "square.grid.2x2")
            } open: { go(.overview) }
            SidebarRow(selected: current == .shared, accent: Theme.ink, space: selectionSpace) {
                pageRow("Shared", icon: "person.2")
            } open: { go(.shared) }
            SidebarRow(selected: current == .history, accent: Theme.ink, space: selectionSpace) {
                pageRow("Cost history", icon: "chart.bar.xaxis")
            } open: { go(.history) }
            SidebarRow(selected: current == .keys, accent: Theme.ink, space: selectionSpace) {
                pageRow("Keys", icon: "key")
            } open: { go(.keys) }
            Section {
                ForEach(cards.filter { $0.status == .active }) { card in
                    appRow(card)
                }
                .onMove { model.moveInSidebar(.active, from: $0, to: $1) }
            } header: {
                header("Active")
            }
            Section {
                ForEach(cards.filter { $0.status == .resting }) { card in
                    appRow(card)
                }
                .onMove { model.moveInSidebar(.resting, from: $0, to: $1) }
            } header: {
                header("Resting")
            }
        }
        .listStyle(.sidebar)
        .animation(Motion.settle, value: current)
        .animation(Motion.settle, value: cards.map(\.id))
        .safeAreaInset(edge: .bottom, spacing: 0) { TotalButton() }
        // Rows keep their place once shown; new apps join at the end.
        .task(id: Set(model.cards.map(\.id))) { model.settleSidebarOrder() }
    }

    /// App pages with a popover open keep their app selected.
    private var current: Route? {
        switch model.route {
        case .appCosts(let id): .app(id)
        case .palette: nil
        default: model.route
        }
    }

    private func go(_ route: Route) {
        guard route != model.route else { return }
        model.route = route
        model.panel = nil
    }

    private func appRow(_ card: Card) -> some View {
        let accent = Color(cardAccent: card.accent)
        return SidebarRow(selected: current == .app(card.id), accent: accent, space: selectionSpace) {
            SidebarAppRow(
                card: card, updated: model.store.isUpdated(card.id), pinned: model.isPinned(card.id),
                missingKeys: model.keys.keys(card.id)?.missing ?? 0
            )
                .opacity(card.status == .resting ? 0.55 : 1)
        } open: { go(.app(card.id)) }
        .keepOnTopMenu(card.id)
    }

    private func pageRow(_ title: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(Theme.plain(13)).frame(width: 18)
            Text(title).font(Theme.plain(13, .semibold))
        }
        .padding(.vertical, 3)
    }

    private func header(_ title: String) -> some View {
        Text(title.uppercased())
            .font(Theme.plain(10, .bold))
            .tracking(1.4)
            .foregroundStyle(Theme.faint)
            .padding(.top, 10)
    }
}

/// One clickable sidebar row. Selected: a soft fill with a little of the app's colour light inside,
/// kept within the row. Otherwise it lights up faintly under the pointer.
struct SidebarRow<Content: View>: View {
    let selected: Bool
    let accent: Color
    let space: Namespace.ID
    @ViewBuilder let content: Content
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 3)
            // The fill reaches past the row's edges without making the row wider: a wider row
            // makes the list scroll sideways and cuts the sidebar off.
            .background {
                Group {
                    if selected {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Theme.ink.opacity(0.08))
                        .overlay(alignment: .leading) {
                            Glow(color: accent, radius: 60).offset(x: -50)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(accent.opacity(0.25)))
                        .matchedGeometryEffect(id: "selected", in: space)
                    } else if hovering {
                        RoundedRectangle(cornerRadius: 10).fill(Theme.ink.opacity(0.04))
                    }
                }
                .padding(.horizontal, -8)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .pointerStyle(.link)
            .onHover { inside in withAnimation(Motion.hover) { hovering = inside } }
    }
}

/// Progress ring, name (with a pin when kept on top), the Now step with its owner glyph, and an
/// accent dot when the card changed.
struct SidebarAppRow: View {
    let card: Card
    let updated: Bool
    var pinned = false
    /// Keys from secrets.yml with no value yet.
    var missingKeys = 0

    var body: some View {
        let accent = Color(cardAccent: card.accent)
        HStack(spacing: 10) {
            ZStack {
                ProgressRing(done: card.doneSteps.count, total: card.steps.count, accent: accent, size: 28, lineWidth: 2, showsLabel: false)
                AppIconView(card: card, size: 22)
            }
            .frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(card.name).font(Theme.plain(13, .medium)).lineLimit(1)
                    if pinned {
                        Image(systemName: "pin.fill").font(Theme.plain(8)).foregroundStyle(Theme.faint)
                    }
                }
                if let now = card.openSteps.first {
                    HStack(spacing: 4) {
                        Image(systemName: OwnerGlyph.symbol(now.owner)).font(Theme.plain(8))
                        Text(now.title).lineLimit(1)
                    }
                    .font(Theme.plain(10.5))
                    .foregroundStyle(Theme.faint)
                }
            }
            Spacer(minLength: 0)
            if missingKeys > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "key.fill").font(Theme.plain(8, .bold))
                    Text("\(missingKeys)").font(Theme.plain(10, .bold))
                }
                .foregroundStyle(Theme.alert)
                .help(missingKeys == 1 ? "1 key missing" : "\(missingKeys) keys missing")
            }
            if updated {
                Circle().fill(accent).frame(width: 6, height: 6)
                    .background(PulseGlow(color: accent.opacity(0.5), radius: 6, solid: true))
            }
        }
        .padding(.vertical, 3)
    }
}

/// "$8.25 / month" (or per year); hover or click opens the breakdown of all apps.
struct TotalButton: View {
    @Environment(AppModel.self) private var model
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        Button {
            model.panel = .totals
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "creditcard")
                Text(Money.text(model.total.perMonth, period) + (period == .month ? " / month" : " / year"))
            }
            .font(Theme.plain(12, .medium))
            .foregroundStyle(Theme.sub)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pointer)
        .onHover { inside in
            if inside, model.panel == nil { model.panel = .totals }
        }
        .padding(.leading, 22).padding(.bottom, 18).padding(.top, 8)
        .panelPopover(.totals, edge: .trailing) { AllCostPopover() }
    }
}
