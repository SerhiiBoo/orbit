import OrbitCore
import SwiftUI

/// Links two to a row, each with its icon, title and address.
struct LinkRows: View {
    let links: [CardLink]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 2) {
            ForEach(Array(links.enumerated()), id: \.offset) { index, link in
                LinkRow(link: link).staggerIn(index + 4, step: 0.025, rise: 4, grow: 0.98)
            }
        }
    }
}

/// The links past the ones on the page.
struct MoreLinksPopover: View {
    let links: [CardLink]

    var body: some View {
        PopoverContent(width: 500, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("More links").font(Theme.plain(15, .semibold))
                    Spacer()
                    Text("\(links.count)").font(Theme.plain(12)).foregroundStyle(Theme.faint)
                }
                ScrollView {
                    LinkRows(links: links)
                }
                .frame(maxHeight: 520)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// One link as an icon, its title and its address.
private struct LinkRow: View {
    let link: CardLink

    var body: some View {
        SafeLinkButton(url: link.url) {
            HStack(spacing: 9) {
                Monogram(name: Monogram.key(link), size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(link.title).font(Theme.plain(12, .semibold)).foregroundStyle(Theme.ink)
                    Text(LinkRow.address(link.url)).font(Theme.plain(10.5)).foregroundStyle(Theme.faint)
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

    /// "https://www.example.com/a/b/" → "example.com/a/b".
    static func address(_ url: URL) -> String {
        var text = url.absoluteString
        for prefix in ["https://", "http://", "www."] where text.hasPrefix(prefix) {
            text.removeFirst(prefix.count)
        }
        if text.hasSuffix("/") { text.removeLast() }
        return text
    }
}
