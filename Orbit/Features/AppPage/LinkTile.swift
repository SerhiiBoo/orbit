import OrbitCore
import SwiftUI

/// A link as an icon with a short label. Hovering shows its address above the icon.
struct LinkTile: View {
    let link: CardLink
    @State private var hovering = false

    var body: some View {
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
        .onHover { hovering = $0 }
        .overlay(alignment: .top) {
            if hovering || LinkTile.forcedHover(link) {
                LinkAddress(url: link.url, title: link.title)
                    .fixedSize()
                    .offset(y: -46)
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .offset(y: 4)))
            }
        }
        .zIndex(hovering ? 1 : 0)
        .animation(Motion.hover, value: hovering)
    }

    /// `-hoverLink <title>` draws that link hovered in snapshots.
    private static func forcedHover(_ link: CardLink) -> Bool {
        #if DEBUG
        LaunchOptions.current.hoverLink.map(link.title.hasPrefix) ?? false
        #else
        false
        #endif
    }
}

/// A small tag with a link's full title and its address without the scheme.
struct LinkAddress: View {
    let url: URL
    var title: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let title {
                Text(title).font(Theme.plain(11, .semibold)).foregroundStyle(Theme.ink)
            }
            Text(LinkAddress.text(url)).font(Theme.plain(10.5)).foregroundStyle(Theme.sub)
        }
        .lineLimit(1)
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 8).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.ink.opacity(0.1)))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
    }

    /// "https://www.example.com/a/b/" → "example.com/a/b", cut in the middle past 48 characters.
    static func text(_ url: URL) -> String {
        var text = url.absoluteString
        for prefix in ["https://", "http://", "www."] where text.hasPrefix(prefix) {
            text.removeFirst(prefix.count)
        }
        if text.hasSuffix("/") { text.removeLast() }
        guard text.count > 48 else { return text }
        return String(text.prefix(30)) + "…" + String(text.suffix(17))
    }
}
