import OrbitCore
import SwiftUI

/// The card's pinned links as small icons; hovering shows the link's title and address, a click opens it.
struct LinkIcons: View {
    let links: [CardLink]
    var size: CGFloat = 24

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(links.enumerated()), id: \.offset) { _, link in
                LinkIcon(link: link, size: size)
            }
        }
    }
}

private struct LinkIcon: View {
    let link: CardLink
    let size: CGFloat
    @State private var hovering = false

    var body: some View {
        SafeLinkButton(url: link.url) {
            Monogram(name: Monogram.key(link), size: size)
                .hoverPop(scale: 1.15)
        }
        .buttonStyle(.pointer)
        .onHover { hovering = $0 }
        .overlay(alignment: .top) {
            if hovering {
                LinkTag(link: link)
                    .fixedSize()
                    .alignmentGuide(.top) { $0[.bottom] + 8 }
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .offset(y: 4)))
            }
        }
        .zIndex(hovering ? 1 : 0)
        .animation(Motion.hover, value: hovering)
    }
}

/// A small floating tag with a link's title and its address.
struct LinkTag: View {
    let link: CardLink

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(link.title).font(Theme.plain(11, .semibold)).foregroundStyle(Theme.ink)
            Text(SafeLink.address(link.url)).font(Theme.plain(10.5)).foregroundStyle(Theme.sub)
                .truncationMode(.middle)
        }
        .lineLimit(1)
        .frame(maxWidth: 320, alignment: .leading)
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 8).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.ink.opacity(0.1)))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
    }
}
