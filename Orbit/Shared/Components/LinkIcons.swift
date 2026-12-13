import OrbitCore
import SwiftUI

/// The card's pinned links as small icons; a click opens the link.
struct LinkIcons: View {
    let links: [CardLink]
    var size: CGFloat = 24

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(links.enumerated()), id: \.offset) { _, link in
                SafeLinkButton(url: link.url) {
                    Monogram(name: Monogram.key(link), size: size)
                        .hoverPop(scale: 1.15)
                }
                .buttonStyle(.pointer)
                .help(link.title)
            }
        }
    }
}
