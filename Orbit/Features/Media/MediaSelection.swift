import OrbitCore
import SwiftUI

/// The images picked to copy, share or trash together. A value: each change returns a new selection.
struct MediaSelection: Equatable {
    private(set) var urls: Set<URL> = []
    /// The last image picked on its own; ⇧-click selects from here.
    private(set) var anchor: URL?

    var isEmpty: Bool { urls.isEmpty }
    var count: Int { urls.count }

    func contains(_ item: MediaItem) -> Bool { urls.contains(item.url) }

    /// The picked images in the order they show in `list`.
    func items(in list: [MediaItem]) -> [MediaItem] { list.filter { urls.contains($0.url) } }

    /// Adds or removes one image, and picks it as the start of a ⇧ range.
    func toggling(_ item: MediaItem) -> MediaSelection {
        var next = self
        if urls.contains(item.url) { next.urls.remove(item.url) } else { next.urls.insert(item.url) }
        next.anchor = item.url
        return next
    }

    /// Adds every image between the anchor and this one, as Finder does with ⇧-click.
    func extending(to item: MediaItem, in list: [MediaItem]) -> MediaSelection {
        guard let anchor, let from = list.firstIndex(where: { $0.url == anchor }),
              let to = list.firstIndex(of: item) else { return toggling(item) }
        var next = self
        next.urls.formUnion(list[min(from, to)...max(from, to)].map(\.url))
        return next
    }

    func all(_ list: [MediaItem]) -> MediaSelection {
        MediaSelection(urls: Set(list.map(\.url)), anchor: list.first?.url)
    }

    /// Drops images that are gone (trashed, or removed by an agent).
    func keeping(_ list: [MediaItem]) -> MediaSelection {
        let present = Set(list.map(\.url))
        return MediaSelection(urls: urls.intersection(present), anchor: anchor.flatMap { present.contains($0) ? $0 : nil })
    }
}

/// Shown over the grid while images are picked: the count and what can be done to all of them.
struct MediaSelectionBar: View {
    let picked: [MediaItem]
    let total: Int
    let copy: () -> Void
    let trash: () -> Void
    let selectAll: () -> Void
    let clear: () -> Void
    @State private var copied = false

    var body: some View {
        HStack(spacing: 10) {
            Text("\(picked.count) selected").font(Theme.plain(13, .semibold))
            if picked.count < total {
                Button("Select All", action: selectAll)
                    .font(Theme.plain(11)).foregroundStyle(Theme.sub)
                    .buttonStyle(.pointer)
                    .keyboardShortcut("a", modifiers: .command)
            }
            Spacer()
            Button {
                copy()
                copied = true
            } label: {
                Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .keyboardShortcut("c", modifiers: .command)
            ShareLink(items: picked.map(\.url)) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            Button(action: trash) {
                Label("Delete", systemImage: "trash")
            }
            .keyboardShortcut(.delete, modifiers: [])
            Button(action: clear) {
                Image(systemName: "xmark").font(Theme.plain(11, .semibold))
            }
            .help("Clear the selection (Esc)")
            .keyboardShortcut(.cancelAction)
        }
        .onChange(of: picked.map(\.url)) { copied = false }
    }
}
