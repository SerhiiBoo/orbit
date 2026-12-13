import OrbitCore
import SwiftUI

/// Up to 12 links as rows, pinned first; "+ add · N more" opens the rest in a popover.
struct LinksRow: View {
    @Environment(AppModel.self) private var model
    let card: Card
    private static let shownCount = 12

    var body: some View {
        let pinned = card.pinnedLinks
        let rest = card.links.filter { link in !pinned.contains { $0.url == link.url } }
        let all = pinned + rest
        let shown = Array(all.prefix(LinksRow.shownCount))
        let more = Array(all.dropFirst(LinksRow.shownCount))
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                SectionLabel(title: "Links")
                addButton
                if !more.isEmpty {
                    Text(" · ").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                    moreButton(more)
                }
            }
            LinkRows(links: shown)
                .padding(.horizontal, -6)
        }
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

    private func moreButton(_ more: [CardLink]) -> some View {
        Button {
            model.panel = .moreLinks
        } label: {
            Text("\(more.count) more").font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
        .buttonStyle(.pointer)
        .panelPopover(.moreLinks) { MoreLinksPopover(links: more) }
    }
}
