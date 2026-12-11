import AppKit
import OrbitCore
import SwiftUI

/// Services and accounts several apps use: prices (edited here), which apps use each, links, accounts.
struct SharedPageView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: String?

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
        let total = model.total.shared
        return ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(shared.name).font(Theme.rounded(40, .bold))
                    Spacer()
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Money.text(total.compactMap(\.perMonth).reduce(0, +))).font(Theme.rounded(20, .semibold))
                        Text("per month").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                    }
                }
                HStack(alignment: .top, spacing: 44) {
                    services(shared)
                        .frame(width: 560, alignment: .topLeading)
                    VStack(alignment: .leading, spacing: 44) {
                        links(shared)
                        accounts(shared)
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
            .padding(.horizontal, 44)
            .padding(.top, 92)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.never)
        .ignoresSafeArea(.container, edges: .top)
    }

    private func services(_ shared: Card) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "Services")
            ForEach(Array(shared.services.enumerated()), id: \.offset) { _, service in
                CostRow(name: service.name, detail: detail(service)) { price(service) }
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.ink.opacity(0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.hair))
            }
        }
    }

    /// "team 7SVX3S6K79 · Vivi, Postboard, Attiko"
    private func detail(_ service: ServiceLine) -> String {
        let users = model.cards.filter { card in service.sharedID.map(card.shared.contains) ?? false }.map(\.name)
        let usedBy = users.isEmpty ? "no app yet" : users.joined(separator: ", ")
        return [service.purpose, usedBy].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder
    private func price(_ service: ServiceLine) -> some View {
        if editing == service.name {
            PriceField(price: service.price) { price in
                editing = nil
                if price != service.price { model.edit(OrbitFiles.sharedID, .setPrice(service: service.name, price)) }
            } onCancel: {
                editing = nil
            }
        } else {
            Button { editing = service.name } label: {
                HStack(spacing: 6) {
                    if let label = Money.label(service.price) {
                        Text(label).font(Theme.rounded(13, .semibold))
                    } else {
                        PriceLabel(perMonth: nil)
                    }
                }
            }
            .buttonStyle(.plain)
            .help("Set the price")
        }
    }

    private func links(_ shared: Card) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "Links")
            HStack(spacing: 10) {
                ForEach(shared.links, id: \.url) { link in
                    Button {
                        NSWorkspace.shared.open(link.url)
                    } label: {
                        VStack(spacing: 5) {
                            Monogram(name: Monogram.key(link), size: 34)
                            Text(shortTitle(link.title).components(separatedBy: " ").first ?? "")
                                .font(Theme.plain(10)).foregroundStyle(Theme.sub).lineLimit(1)
                        }
                        .frame(width: 56)
                    }
                    .buttonStyle(.plain)
                    .help(link.title)
                }
            }
        }
    }

    private func accounts(_ shared: Card) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title: "Accounts")
            ForEach(Array(shared.accounts.enumerated()), id: \.offset) { _, account in
                HStack(spacing: 10) {
                    Text(account.kind).font(Theme.plain(12)).foregroundStyle(Theme.faint).frame(width: 90, alignment: .leading)
                    Text(account.value).font(Theme.plain(13)).lineLimit(1)
                }
            }
        }
    }
}
