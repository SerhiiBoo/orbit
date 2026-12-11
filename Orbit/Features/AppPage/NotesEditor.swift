import OrbitCore
import SwiftUI

/// Serhii's notes, one per line, edited in place; saved when the editor closes.
struct NotesEditor: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var text: String
    /// The notes as the editor opened; a save over notes changed elsewhere since is refused.
    @State private var opened: [String]

    init(card: Card) {
        self.card = card
        _text = State(initialValue: card.notes.joined(separator: "\n"))
        _opened = State(initialValue: card.notes)
    }

    var body: some View {
        PopoverContent(width: 380) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "note.text").foregroundStyle(Theme.notesTint.opacity(0.8))
                    Text("NOTES").tracking(1.4)
                    Spacer()
                    Text("one per line").foregroundStyle(Theme.faint)
                }
                .font(Theme.plain(11, .bold))
                .foregroundStyle(Theme.sub)
                TextEditor(text: $text)
                    .font(Theme.plain(13))
                    .scrollContentBackground(.hidden)
                    .frame(height: 140)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.notesTint.opacity(0.06)))
            }
        }
        .onDisappear(perform: save)
    }

    private func save() {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let opened = opened
        Task { await model.saveNotes(card.id, opened: opened, lines: lines) }
    }
}
