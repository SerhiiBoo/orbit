import OrbitCore
import SwiftUI

/// Paste a URL; title and icon come from the address (no page fetch). A 7th pin names the link that moves to More.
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
                if pinned, let losing = model.pinLosing(card) {
                    Text("\(Card.maxPinnedLinks) links are pinned. This one replaces \(losing.title), which moves to More links.")
                        .font(Theme.plain(11))
                        .foregroundStyle(Theme.notice)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer()
                    Button { model.panel = nil } label: { Pill(title: "Cancel") }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.cancelAction)
                    Button { add(url, shownTitle) } label: { Pill(title: "Add", filled: true, accent: Theme.confirm) }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.defaultAction)
                        .disabled(url == nil || shownTitle.isEmpty)
                        .opacity(url == nil ? 0.5 : 1)
                }
            }
        }
    }

    private func titleBinding(_ shown: String) -> Binding<String> {
        Binding(get: { shown }, set: { title = $0; titleEdited = true })
    }

    private func add(_ url: URL?, _ title: String) {
        guard let url, !title.isEmpty else { return }
        model.addLink(card.id, CardLink(title: title, url: url, pinned: pinned))
    }

    /// Only http(s) addresses with a host; "example.com" gets https added.
    static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return nil }
        let full = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let url = URL(string: full), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host(), host.contains(".") else { return nil }
        return url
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
