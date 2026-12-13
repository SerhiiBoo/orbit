import OrbitCore
import SwiftUI

/// The six pinned links as icons with a short label; "+ add · N more".
struct LinksRow: View {
    @Environment(AppModel.self) private var model
    let card: Card

    var body: some View {
        let pinned = card.pinnedLinks
        let more = card.links.filter { link in !pinned.contains { $0.url == link.url } }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                SectionLabel(title: "Links")
                addButton
                Text(" · ").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                moreMenu(more)
            }
            HStack(spacing: 10) {
                ForEach(Array(pinned.enumerated()), id: \.offset) { index, link in
                    SafeLinkButton(url: link.url) {
                        VStack(spacing: 5) {
                            Monogram(name: Monogram.key(link), size: 34)
                                .hoverPop(scale: 1.12)
                            Text(shortTitle(link.title).components(separatedBy: " ").first ?? "")
                                .font(Theme.plain(10)).foregroundStyle(Theme.sub).lineLimit(1)
                        }
                        .frame(width: 56)
                    }
                    .buttonStyle(.plain)
                    .help(link.title)
                    .staggerIn(index + 4, step: 0.04, rise: 4, grow: 0.6)
                }
            }
        }
    }

    private var addButton: some View {
        Button {
            model.draft = ""
            model.panel = .addLink
        } label: {
            Text("+ add").font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
        .buttonStyle(.plain)
        .panelPopover(.addLink) { AddLinkPopover(card: card) }
    }

    private func moreMenu(_ more: [CardLink]) -> some View {
        Menu {
            ForEach(Array(more.enumerated()), id: \.offset) { _, link in
                Button(link.title) { SafeLink.open(link.url) }
                    .disabled(!SafeLink.isAllowed(link.url))
            }
        } label: {
            Text("\(more.count) more").font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .pointerStyle(.link)
        .fixedSize()
        .disabled(more.isEmpty)
    }
}
