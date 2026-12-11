import AppKit
import OrbitCore
import SwiftUI

/// The card's pinned links as small icons; a click opens the link.
struct LinkIcons: View {
    let links: [CardLink]
    var size: CGFloat = 24

    var body: some View {
        HStack(spacing: 8) {
            ForEach(links, id: \.url) { link in
                Button {
                    NSWorkspace.shared.open(link.url)
                } label: {
                    Monogram(name: Monogram.key(link), size: size)
                }
                .buttonStyle(.plain)
                .help(link.title)
            }
        }
    }
}
