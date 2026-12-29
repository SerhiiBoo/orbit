import OrbitCore
import SwiftUI

/// Paste a URL; title and icon come from the address (no page fetch). A pin past the sixth names the links that move to More.
struct AddLinkPopover: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var title = ""
    @State private var titleEdited = false
    @State private var pinned = true

    var body: some View {
        @Bindable var model = model
        let url = AddLinkPopover.url(from: model.draft)
        let shownTitle = titleEdited ? title : url.map(AddLinkPopover.title(for:)) ?? ""
        let existing = url.flatMap { url in card.links.first { $0.hasAddress(url) } }
        PopoverContent(width: 400, padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Add link").font(Theme.plain(17, .semibold))
                TextField("https://", text: $model.draft)
                    .textFieldStyle(.plain)
                    .font(Theme.plain(12))
                    .foregroundStyle(Color.accentColor)
                    .lineLimit(1)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.ink.opacity(0.06)))
                if let refusal = AddLinkPopover.refusal(for: model.draft) {
                    Text(refusal).font(Theme.plain(11)).foregroundStyle(Theme.notice)
                }
                if let existing {
                    Text("Already here as “\(existing.title)”." + (existing.pinned ? "" : " Right-click it to pin it."))
                        .font(Theme.plain(11))
                        .foregroundStyle(Theme.notice)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let url {
                    HStack(spacing: 10) {
                        Monogram(name: shownTitle + " " + (url.host() ?? ""), size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            TextField("Title", text: titleBinding(shownTitle))
                                .textFieldStyle(.plain)
                                .font(Theme.plain(14, .semibold))
                            Text("title and icon from the address").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                        }
                    }
                }
                HStack(spacing: 8) {
                    Image(systemName: "pin.fill").font(Theme.plain(11))
                    Text("Pin on the card").font(Theme.plain(13))
                    Spacer()
                    Toggle("Pin on the card", isOn: $pinned).toggleStyle(.switch).labelsHidden().tint(Theme.toggleOn)
                }
                let losing = model.pinsLosing(card).map(\.title)
                if pinned, existing == nil, !losing.isEmpty {
                    Text("\(card.links.filter(\.pinned).count) links are pinned. This one replaces \(losing.joined(separator: " and ")), which \(losing.count == 1 ? "moves" : "move") to More links.")
                        .font(Theme.plain(11))
                        .foregroundStyle(Theme.notice)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer()
                    Button { model.panel = nil } label: { Pill(title: "Cancel") }
                        .buttonStyle(.pointer)
                        .keyboardShortcut(.cancelAction)
                    Button { add(url, shownTitle) } label: { Pill(title: "Add", filled: true, accent: Theme.confirm) }
                        .buttonStyle(.pointer)
                        .keyboardShortcut(.defaultAction)
                        .disabled(url == nil || shownTitle.isEmpty || existing != nil)
                        .opacity(url == nil || existing != nil ? 0.5 : 1)
                }
            }
        }
    }

    private func titleBinding(_ shown: String) -> Binding<String> {
        Binding(get: { shown }, set: { title = $0; titleEdited = true })
    }

    private func add(_ url: URL?, _ title: String) {
        guard let url, !title.isEmpty else { return }
        Task { await model.addLink(card.id, CardLink(title: title, url: url, pinned: pinned)) }
    }

    /// http(s) addresses with a host, or obsidian links; "example.com" gets https added.
    static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return nil }
        let full = scheme(of: trimmed) == nil ? "https://" + trimmed : trimmed
        guard let url = URL(string: full), SafeLink.isAllowed(url) else { return nil }
        if url.scheme?.lowercased() == "obsidian" { return url }
        guard let host = url.host(), host.contains(".") else { return nil }
        return url
    }

    /// The message for an address with a scheme Orbit won't open (`file:`, `mailto:`, `javascript:`).
    static func refusal(for text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let scheme = scheme(of: trimmed), !SafeLink.schemes.contains(scheme) else { return nil }
        return "Orbit opens only http, https and obsidian links."
    }

    /// The `name:` at the start of the text, lowercased. "example.com:8080" has none: a scheme has no dot.
    private static func scheme(of text: String) -> String? {
        guard let colon = text.firstIndex(of: ":") else { return nil }
        let name = text[..<colon]
        guard let first = name.first, first.isLetter,
              name.allSatisfy({ $0.isLetter || $0.isNumber || "+-".contains($0) }) else { return nil }
        // "localhost:3000" and "example.com:8080/x" are hosts with a port, not schemes.
        let rest = text[text.index(after: colon)...]
        if rest.first?.isNumber == true { return nil }
        return name.lowercased()
    }

    /// Last path part in words ("review/guidelines/" → "Guidelines"), else the host without "www.".
    static func title(for url: URL) -> String {
        let last = url.pathComponents.last { $0 != "/" && !$0.isEmpty }
        if let last {
            let words = last.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
            return words.prefix(1).uppercased() + words.dropFirst()
        }
        return (url.host() ?? "").replacingOccurrences(of: "www.", with: "")
    }
}
