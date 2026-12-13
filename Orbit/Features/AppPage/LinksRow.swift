import OrbitCore
import SwiftUI

/// The six pinned links as icons with a short label; "+ add · N more" opens the rest below them.
struct LinksRow: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var expanded = LinksRow.startsExpanded

    var body: some View {
        let pinned = card.pinnedLinks
        let more = card.links.filter { link in !pinned.contains { $0.url == link.url } }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                SectionLabel(title: "Links")
                addButton
                Text(" · ").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                moreButton(more)
            }
            HStack(spacing: 10) {
                ForEach(Array(pinned.enumerated()), id: \.offset) { index, link in
                    LinkTile(link: link)
                        .staggerIn(index + 4, step: 0.04, rise: 4, grow: 0.6)
                }
            }
            if expanded, !more.isEmpty {
                MoreLinks(links: more)
                    .padding(.top, 4)
                    .transition(.opacity.combined(with: .offset(y: -6)))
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
        .buttonStyle(.pointer)
        .panelPopover(.addLink) { AddLinkPopover(card: card) }
    }

    private func moreButton(_ more: [CardLink]) -> some View {
        Button {
            withAnimation(Motion.settle) { expanded.toggle() }
        } label: {
            Text(expanded ? "show less" : "\(more.count) more")
                .font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
        .buttonStyle(.pointer)
        .disabled(more.isEmpty)
    }

    /// `-route app/<id>/more-links` starts with the rest open.
    private static var startsExpanded: Bool {
        #if DEBUG
        LaunchOptions.current.route?.hasSuffix("/more-links") ?? false
        #else
        false
        #endif
    }
}
