import OrbitCore
import SwiftUI

/// Up to 12 links as rows, pinned first; group chips filter them; "+ add · N more" opens every link.
struct LinksRow: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var filter: LinkCategory?
    private static let shownCount = 12

    var body: some View {
        let categories = LinkCategories.shared
        let pinned = card.pinnedLinks
        let rest = card.links.filter { link in !pinned.contains { $0.url == link.url } }
        let all = pinned + rest
        let filtered = filter.map { category in all.filter { categories.category($0) == category } } ?? all
        let shown = Array(filtered.prefix(LinksRow.shownCount))
        let more = Array(all.dropFirst(LinksRow.shownCount))
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                SectionLabel(title: "Links")
                addButton
                if !all.isEmpty {
                    Text(" · ").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                    allButton(more: filter == nil ? more.count : 0)
                }
            }
            groupChips(all)
            LinkRows(links: shown)
                .padding(.horizontal, -6)
                .animation(Motion.settle, value: filter)
        }
        .task(id: card.links.map(\.url)) { await categories.sort(card.links) }
        .onChange(of: card.id) { filter = nil }
    }

    /// One chip per group the card's links fall into, with a count; shown only when there are two or more groups.
    @ViewBuilder
    private func groupChips(_ links: [CardLink]) -> some View {
        let counts = Dictionary(grouping: links) { LinkCategories.shared.category($0) }.mapValues(\.count)
        let present = LinkCategory.allCases.filter { counts[$0] != nil }
        if present.count > 1 {
            HStack(spacing: 6) {
                Image(systemName: "sparkles").font(Theme.plain(10)).foregroundStyle(Theme.faint)
                    .help(OnDeviceAI.isAvailable
                        ? "Grouped by Apple Intelligence on this Mac. Right-click a link to move it."
                        : "Grouped by keywords. Right-click a link to move it.")
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        chip("All", count: links.count, selected: filter == nil) { filter = nil }
                        ForEach(present, id: \.self) { category in
                            chip(category.title, count: counts[category] ?? 0, selected: filter == category) {
                                filter = filter == category ? nil : category
                            }
                        }
                    }
                    .padding(.vertical, 1)
                }
                .scrollIndicators(.never)
            }
        }
    }

    private func chip(_ title: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { withAnimation(Motion.settle) { action() } }) {
            HStack(spacing: 4) {
                Text(title).font(Theme.plain(11, .medium)).foregroundStyle(selected ? Theme.ink : Theme.sub)
                Text("\(count)").font(Theme.plain(10)).foregroundStyle(Theme.faint)
            }
            .fixedSize()
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(Capsule().fill(Theme.ink.opacity(selected ? 0.12 : 0.04)))
            .overlay(Capsule().stroke(Theme.ink.opacity(selected ? 0.14 : 0)))
        }
        .buttonStyle(.pointer)
    }

    private var addButton: some View {
        Button {
            model.draft = ""
            model.panel = .addLink
        } label: {
            Text("+ add").font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
        .buttonStyle(.pointer)
        .panelPopover(.addLink) { AddLinkPopover(card: card) }
    }

    /// "N more" when some links don't fit, else "order"; both open every link, where they can be reordered.
    private func allButton(more: Int) -> some View {
        Button {
            model.panel = .moreLinks
        } label: {
            Text(more > 0 ? "\(more) more" : "order").font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
        .buttonStyle(.pointer)
        .panelPopover(.moreLinks) { AllLinksPopover(card: card) }
    }
}
