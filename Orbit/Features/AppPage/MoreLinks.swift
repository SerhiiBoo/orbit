import OrbitCore
import SwiftUI

/// The links that aren't pinned, two to a row, each with its title and address.
struct MoreLinks: View {
    let links: [CardLink]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 2) {
            ForEach(Array(links.enumerated()), id: \.offset) { index, link in
                MoreLinkRow(link: link).staggerIn(index, step: 0.025, rise: 4, grow: 0.98)
            }
        }
    }
}

/// One link as an icon, its title and its address.
private struct MoreLinkRow: View {
    let link: CardLink

    var body: some View {
        SafeLinkButton(url: link.url) {
            HStack(spacing: 9) {
                Monogram(name: Monogram.key(link), size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(link.title).font(Theme.plain(12, .semibold)).foregroundStyle(Theme.ink)
                    Text(LinkAddress.text(link.url)).font(Theme.plain(10.5)).foregroundStyle(Theme.faint)
                        .truncationMode(.middle)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(6)
            .contentShape(Rectangle())
            .hoverHighlight(cornerRadius: 9)
        }
        .buttonStyle(.plain)
        .help(link.url.absoluteString)
    }
}
