import AppKit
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
                ForEach(pinned, id: \.url) { link in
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
            ForEach(more, id: \.url) { link in
                Button(link.title) { NSWorkspace.shared.open(link.url) }
            }
        } label: {
            Text("\(more.count) more").font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(more.isEmpty)
    }
}
