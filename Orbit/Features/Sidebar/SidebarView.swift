import OrbitCore
import SwiftUI

/// Native sidebar: Overview, Shared, then active and resting apps, and the monthly total at the bottom.
struct SidebarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let ordered = model.orderedCards
        List(selection: selection) {
            row("Overview", icon: "square.grid.2x2").tag(Route.overview)
            row("Shared", icon: "person.2").tag(Route.shared)
            Section {
                ForEach(ordered.filter { $0.status == .active }) { card in
                    appRow(card)
                }
            } header: {
                header("Active")
            }
            Section {
                ForEach(ordered.filter { $0.status == .resting }) { card in
                    appRow(card).opacity(0.55)
                }
            } header: {
                header("Resting")
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) { TotalButton() }
    }

    /// App pages with a popover open keep their app selected.
    private var selection: Binding<Route?> {
        Binding(
            get: {
                switch model.route {
                case .appCosts(let id): .app(id)
                case .palette: nil
                default: model.route
                }
            },
            set: { route in
                guard let route, route != model.route else { return }
                model.route = route
                model.panel = nil
            }
        )
    }

    private func appRow(_ card: Card) -> some View {
        SidebarAppRow(
            card: card,
            updated: model.store.isUpdated(card.id),
            pinned: model.isPinned(card.id),
            selected: selection.wrappedValue == .app(card.id)
        )
        .tag(Route.app(card.id))
        .keepOnTopMenu(card.id)
    }

    private func row(_ title: String, icon: String) -> some View {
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

/// Progress ring, name (with a pin when kept on top), the Now step with its owner glyph, and an
/// accent dot when the card changed. The selected row glows softly in its accent.
struct SidebarAppRow: View {
    let card: Card
    let updated: Bool
    var pinned = false
    var selected = false

    var body: some View {
        let accent = Color(cardAccent: card.accent)
        HStack(spacing: 10) {
            ProgressRing(done: card.doneSteps.count, total: card.steps.count, accent: accent, size: 15, lineWidth: 2.5, showsLabel: false)
                .frame(width: 18)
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
            if updated {
                Circle().fill(accent).frame(width: 6, height: 6)
                    .background(Circle().fill(accent.opacity(0.5)).frame(width: 12, height: 12).breathe())
            }
        }
        .padding(.vertical, 3)
        .background(alignment: .leading) {
            if selected {
                Glow(color: accent, radius: 70).opacity(0.9).offset(x: -60)
            }
        }
    }
}

/// "$8.25 / month"; hover or click opens the breakdown of all apps.
struct TotalButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            model.panel = .totals
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "creditcard")
                Text(Money.text(model.total.perMonth) + " / month")
            }
            .font(Theme.plain(12, .medium))
            .foregroundStyle(Theme.sub)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside, model.panel == nil { model.panel = .totals }
        }
        .padding(.leading, 22).padding(.bottom, 18).padding(.top, 8)
        .panelPopover(.totals, edge: .trailing) { AllCostPopover() }
    }
}
