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
                if !all.isEmpty {
                    Text(" · ").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                    allButton(more: more.count)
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
