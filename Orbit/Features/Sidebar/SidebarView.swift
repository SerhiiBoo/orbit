import OrbitCore
import SwiftUI

/// Native sidebar: Overview, Shared, then active and resting apps, and the monthly total at the bottom.
struct SidebarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List(selection: selection) {
            row("Overview", icon: "square.grid.2x2").tag(Route.overview)
            row("Shared", icon: "person.2").tag(Route.shared)
            Section {
                ForEach(model.cards.filter { $0.status == .active }) { card in
                    SidebarAppRow(card: card, updated: model.store.isUpdated(card.id)).tag(Route.app(card.id))
                }
            } header: {
                header("Active")
            }
            Section {
                ForEach(model.cards.filter { $0.status == .resting }) { card in
                    SidebarAppRow(card: card, updated: model.store.isUpdated(card.id))
                        .opacity(0.55)
                        .tag(Route.app(card.id))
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

/// Accent dot, name, the Now step with its owner glyph, and an accent dot when the card changed.
struct SidebarAppRow: View {
    let card: Card
    let updated: Bool

    var body: some View {
        let accent = Color(cardAccent: card.accent)
        HStack(spacing: 10) {
            Circle().fill(accent).frame(width: 9, height: 9).frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(card.name).font(Theme.plain(13, .medium)).lineLimit(1)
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
            }
        }
        .padding(.vertical, 3)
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
