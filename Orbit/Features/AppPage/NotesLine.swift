import OrbitCore
import SwiftUI

/// Serhii's first note in one line with "+N" for the rest, and "Open in Obsidian".
struct NotesLine: View {
    @Environment(AppModel.self) private var model
    let card: Card

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            line
            HStack(spacing: 0) {
                obsidianButton
                if !card.skipped.isEmpty {
                    Text("  ·  ").font(Theme.plain(12)).foregroundStyle(Theme.faint)
                    SkippedNote(lines: card.skipped)
                }
            }
        }
    }

    private var line: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "note.text").font(Theme.plain(12)).foregroundStyle(Theme.notesTint.opacity(0.8))
            Text(card.notes.first ?? "Add a note")
                .font(Theme.plain(12))
                .foregroundStyle(card.notes.isEmpty ? Theme.faint : Theme.ink.opacity(0.75))
                .lineLimit(2)
            Spacer(minLength: 0)
            if card.notes.count > 1 {
                Text("+\(card.notes.count - 1)").font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.notesTint.opacity(0.06)))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture { model.panel = .notes }
        .pointerStyle(.link)
        .panelPopover(.notes) { NotesEditor(card: card) }
    }

    private var obsidianButton: some View {
        Button {
            if let url = NotesLine.obsidianURL(model.store.fileURL(card.id)) { SafeLink.open(url) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "doc.text")
                Text("Open in Obsidian")
            }
            .font(Theme.plain(12, .medium))
            .foregroundStyle(Theme.faint)
        }
        .buttonStyle(.pointer)
    }

    /// `obsidian://open?path=<percent-encoded file path>`.
    static func obsidianURL(_ file: URL) -> URL? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?/")
        guard let path = file.path(percentEncoded: false).addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "obsidian://open?path=" + path)
    }
}
