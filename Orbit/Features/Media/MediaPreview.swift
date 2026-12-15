import OrbitCore
import SwiftUI

/// One image large, with its size and the share actions. ← and → (or the side buttons) step through the list,
/// ⌫ moves it to the Trash, Esc goes back.
struct MediaPreview: View {
    @Environment(AppModel.self) private var model
    let item: MediaItem
    let items: [MediaItem]
    /// Both act on the image open when pressed: a keyboard shortcut keeps the action it was first given.
    let move: (Int) -> Void
    let delete: () -> Void
    @State private var copied = false

    var body: some View {
        let index = items.firstIndex(of: item)
        VStack(alignment: .leading, spacing: 14) {
            header
            HStack(spacing: 10) {
                step(-1, from: index)
                MediaThumb(item: item, maxPixel: 2400)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onDrag { NSItemProvider(contentsOf: item.url) ?? NSItemProvider() }
                step(1, from: index)
            }
            .frame(maxHeight: .infinity)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { model.panel = .media(preview: nil) } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("Media")
                }
                .font(Theme.plain(12, .medium)).foregroundStyle(Theme.sub)
            }
            .buttonStyle(.pointer)
            .keyboardShortcut(.cancelAction)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(Theme.plain(13, .semibold)).lineLimit(1).truncationMode(.middle)
                Text(subtitle).font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
            Spacer()
            Button {
                MediaActions.copy(item)
                copied = true
            } label: {
                Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            Button { MediaActions.reveal(item) } label: {
                Label("Finder", systemImage: "folder")
            }
            ShareLink(item: item.url) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            Button(action: delete) {
                Label("Delete", systemImage: "trash")
            }
            .keyboardShortcut(.delete, modifiers: [])
            .help("Move to Trash (⌫)")
        }
        .onChange(of: item) { copied = false }
    }

    /// "Screenshots · 1320 × 2868 · 704 KB · 3 of 35".
    private var subtitle: String {
        let place = items.firstIndex(of: item).map { " · \($0 + 1) of \(items.count)" } ?? ""
        return item.category + " · " + item.sizeText + place
    }

    @ViewBuilder
    private func step(_ offset: Int, from index: Int?) -> some View {
        let target = index.map { $0 + offset }.flatMap { items.indices.contains($0) ? items[$0] : nil }
        Button { move(offset) } label: {
            Image(systemName: offset < 0 ? "chevron.left" : "chevron.right")
                .font(Theme.plain(16, .semibold))
                .frame(width: 32, height: 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pointer)
        .foregroundStyle(target == nil ? Theme.hair : Theme.text)
        .background(Circle().fill(Theme.ink.opacity(target == nil ? 0.02 : 0.07)).frame(width: 40, height: 40))
        .disabled(target == nil)
        // Shortcuts on the buttons work without the image having keyboard focus.
        .keyboardShortcut(offset < 0 ? .leftArrow : .rightArrow, modifiers: [])
        .help(offset < 0 ? "Previous (←)" : "Next (→)")
    }
}
