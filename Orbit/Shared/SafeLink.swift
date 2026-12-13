import AppKit
import SwiftUI

/// Links from cards open only as web pages or Obsidian notes; anything else (file, shell, custom app
/// schemes) could run something on one click, so it is shown as text.
enum SafeLink {
    static let schemes: Set<String> = ["http", "https", "obsidian"]

    static func isAllowed(_ url: URL) -> Bool {
        schemes.contains(url.scheme?.lowercased() ?? "")
    }

    @discardableResult
    static func open(_ url: URL) -> Bool {
        guard isAllowed(url) else { return false }
        return NSWorkspace.shared.open(url)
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

    /// Text links (`[title](url)` and bare addresses) open through `open`, so their scheme is checked too.
    @MainActor static let openAction = OpenURLAction { url in open(url) ? .handled : .discarded }
}

/// A button that opens the link, or the same label as plain text when the link isn't allowed.
struct SafeLinkButton<Label: View>: View {
    let url: URL
    @ViewBuilder let label: Label

    var body: some View {
        if SafeLink.isAllowed(url) {
            Button { SafeLink.open(url) } label: { label }
        } else {
            label.help("Orbit opens only http, https and obsidian links: \(url.absoluteString)")
        }
    }
}
