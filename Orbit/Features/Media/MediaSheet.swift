import OrbitCore
import SwiftUI

/// Every image of the app: category chips over a grid of previews with their sizes, or one image
/// large. Images come in by the Add menu, by dropping them on the sheet, or by agents copying files
/// into `~/brain/media/<app>/<category>/`.
struct MediaSheet: View {
    @Environment(AppModel.self) private var model
    let card: Card
    /// The file name of the image shown large; nil shows the grid.
    @Binding var previewName: String?
    let close: () -> Void
    @State private var items: [MediaItem] = []
    @State private var folders: [String] = []
    @State private var filter: String?
    @State private var dropping = false
    @State private var naming = false
    @State private var newCategory = ""
    @State private var error: String?
    /// "Added 4 images to Screenshots" after a drop or a pick.
    @State private var notice: String?
    /// The images last moved to the Trash, so Undo can put them back.
    @State private var undo: [Undo] = []
    /// Images picked to copy, share or trash together.
    @State private var selection = MediaSelection()
    /// The tile under the pointer shows its Trash button.
    @State private var hovered: URL?
    /// The last image shown large; the grid scrolls to it and rims it on the way back.
    @State private var lastViewed: URL?

    private struct Undo {
        let trashed: URL
        let original: URL
    }
    /// The category chip a drag is over; dropping there files the images under it.
    @State private var chipTarget: String?

    /// Where a drop on the sheet goes: the selected category, or "Unsorted" under All.
    private var dropCategory: String { filter ?? MediaFolder.unsorted }

    private var preview: MediaItem? {
        guard let name = previewName else { return nil }
        return items.first { $0.name == name } ?? items.first { $0.url.path(percentEncoded: false).hasSuffix("/" + name) }
    }

    var body: some View {
        Group {
            VStack(alignment: .leading, spacing: 16) {
                if let preview {
                    MediaPreview(item: preview, items: shown.contains(preview) ? shown : items, move: step, delete: trashOpen, back: { previewName = nil })
                } else {
                    grid
                }
                if let error {
                    Text(error).font(Theme.plain(11)).foregroundStyle(Theme.alert)
                } else if let notice {
                    HStack(spacing: 10) {
                        Text(notice).font(Theme.plain(11)).foregroundStyle(Theme.sub)
                        if !undo.isEmpty {
                            Button("Undo", action: putBack)
                                .font(Theme.plain(11, .semibold))
                                .buttonStyle(.pointer)
                                .keyboardShortcut("z", modifiers: .command)
                        }
                    }
                }
                SheetFooter(hint: hint, primary: "Done", onPrimary: close)
            }
        }
        .padding(22)
        .foregroundStyle(Theme.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay {
            if dropping && chipTarget == nil {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                    Text("Add to \(dropCategory)")
                        .font(Theme.plain(12, .medium)).foregroundStyle(Theme.text)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Capsule().fill(Theme.popover))
                        .overlay(Capsule().stroke(Theme.ink.opacity(0.16)))
                        .padding(.bottom, 80)
                }
                .padding(6).allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL, .image], isTargeted: $dropping) { providers in
            receive(providers, into: dropCategory)
        }
        .task(id: model.mediaVersion) { await reload() }
        .onChange(of: preview?.url, initial: true) { _, url in if let url { lastViewed = url } }
        .onChange(of: filter) { selection = MediaSelection() }
        .alert("New category", isPresented: $naming) {
            TextField("Name", text: $newCategory)
            Button("Cancel", role: .cancel) {}
            Button("Choose images") { add(into: newCategory) }
        } message: {
            Text("A folder with this name is made in the app's media folder.")
        }
    }

    private var hint: String {
        "Drop images or folders here, or on a category · agents add files to ~/brain/media/\(card.id)/<category>/"
    }

    /// The images under the selected category chip.
    private var shown: [MediaItem] {
        filter.map { name in items.filter { $0.category == name } } ?? items
    }

    // MARK: Grid

    private var grid: some View {
        VStack(alignment: .leading, spacing: 14) {
            if selection.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    Text("Media").font(Theme.rounded(20, .semibold))
                    Text("\(items.count)").font(Theme.plain(14)).foregroundStyle(Theme.faint)
                    Spacer()
                    addMenu
                }
            } else {
                MediaSelectionBar(
                    picked: selection.items(in: shown), total: shown.count,
                    copy: { MediaActions.copy(selection.items(in: shown)) },
                    trash: { trash(selection.items(in: shown)) },
                    selectAll: { selection = selection.all(shown) },
                    clear: { selection = MediaSelection() }
                )
                .frame(minHeight: 28)
            }
            chips
            if shown.isEmpty {
                empty
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14)], spacing: 16) {
                            ForEach(shown) { item in tile(item) }
                        }
                        .padding(.vertical, 2)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    // Back from the large view, the grid opens where that image is.
                    .onAppear {
                        if let lastViewed, shown.contains(where: { $0.url == lastViewed }) {
                            proxy.scrollTo(lastViewed, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var chips: some View {
        let counts = Dictionary(grouping: items, by: \.category).mapValues(\.count)
        let names = Array(Set(folders).union(counts.keys)).sorted()
        return ScrollView(.horizontal) {
            HStack(spacing: 6) {
                FilterChip(title: "All", count: items.count, selected: filter == nil) { filter = nil }
                ForEach(names, id: \.self) { name in
                    FilterChip(title: name, count: counts[name] ?? 0, selected: filter == name || chipTarget == name) {
                        filter = filter == name ? nil : name
                    }
                    .onDrop(of: [.fileURL, .image], isTargeted: Binding(
                        get: { chipTarget == name },
                        set: { inside in chipTarget = inside ? name : (chipTarget == name ? nil : chipTarget) }
                    )) { providers in
                        receive(providers, into: name)
                    }
                }
            }
            .padding(.vertical, 1)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
    }

    private func tile(_ item: MediaItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            MediaThumb(item: item)
                .padding(8)
                .frame(height: 150)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.tileFill))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(rim(item), lineWidth: selection.contains(item) ? 2 : 1))
                .overlay(alignment: .topLeading) {
                    if hovered == item.url || !selection.isEmpty {
                        tick(item)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if hovered == item.url && selection.isEmpty {
                        Button { trash(item) } label: {
                            Image(systemName: "trash")
                                .font(Theme.plain(11, .semibold)).foregroundStyle(Theme.text)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(Theme.popover.opacity(0.92)))
                                .overlay(Circle().stroke(Theme.ink.opacity(0.14)))
                        }
                        .buttonStyle(.pointer)
                        .help("Move to Trash")
                        .padding(6)
                    }
                }
            Text(item.name).font(Theme.plain(11, .medium)).foregroundStyle(Theme.text).lineLimit(1).truncationMode(.middle)
            Text(item.sizeText).font(Theme.plain(10)).foregroundStyle(Theme.faint).lineLimit(1)
        }
        .contentShape(Rectangle())
        .onTapGesture { click(item) }
        .pointerStyle(.link)
        .onHover { inside in hovered = inside ? item.url : (hovered == item.url ? nil : hovered) }
        .onDrag { NSItemProvider(contentsOf: item.url) ?? NSItemProvider() }
        .contextMenu { menu(item) }
    }

    /// The accent rim of a picked image, the faint one of the last image seen large, else the plain edge.
    private func rim(_ item: MediaItem) -> Color {
        if selection.contains(item) { return .accentColor }
        return lastViewed == item.url ? Theme.ink.opacity(0.45) : Theme.tileStroke
    }

    /// The round tick in a tile's corner: picks or unpicks the image with the mouse alone.
    private func tick(_ item: MediaItem) -> some View {
        let picked = selection.contains(item)
        return Button { selection = selection.toggling(item) } label: {
            Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                .font(Theme.plain(18, .semibold))
                .foregroundStyle(picked ? Color.accentColor : Theme.text)
                .background(Circle().fill(Theme.popover.opacity(picked ? 1 : 0.7)).padding(2))
        }
        .buttonStyle(.pointer)
        .help(picked ? "Unselect" : "Select")
        .padding(6)
    }

    /// ⇧-click picks a range, ⌘-click one more; while images are picked a click picks or unpicks.
    /// Otherwise a click opens the image large.
    private func click(_ item: MediaItem) {
        let keys = NSEvent.modifierFlags
        if keys.contains(.shift) {
            selection = selection.extending(to: item, in: shown)
        } else if keys.contains(.command) || !selection.isEmpty {
            selection = selection.toggling(item)
        } else {
            open(item)
        }
    }

    /// Acts on all picked images when the right-clicked one is among them, else on that one.
    @ViewBuilder
    private func menu(_ item: MediaItem) -> some View {
        let group = selection.contains(item) ? selection.items(in: shown) : [item]
        if group.count > 1 {
            Button("Copy \(group.count) Images") { MediaActions.copy(group) }
            ShareLink(items: group.map(\.url)) { Text("Share \(group.count) Images…") }
            Divider()
            Button("Move \(group.count) Images to Trash") { trash(group) }
        } else {
            Button("Open Large") { open(item) }
            Button("Copy") { MediaActions.copy(item) }
            ShareLink(item: item.url) { Text("Share…") }
            Button("Show in Finder") { MediaActions.reveal(item) }
            Divider()
            Button("Move to Trash") { trash(item) }
        }
    }

    /// The empty category (or app) is itself the add action.
    private var empty: some View {
        Button { add(into: filter ?? MediaFolder.starterCategories[0]) } label: {
            VStack(spacing: 8) {
                Image(systemName: "photo.badge.plus").font(Theme.plain(22))
                Text("Add images").font(Theme.plain(13, .medium))
                Text("or drop them here").font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
            .foregroundStyle(Theme.sub)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.ink.opacity(0.03)))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [5, 5])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pointer)
    }

    private var addMenu: some View {
        Menu {
            let names = Array(Set(folders).union(MediaFolder.starterCategories)).sorted()
            ForEach(names, id: \.self) { name in
                Button(name) { add(into: name) }
            }
            Divider()
            Button("New Category…") {
                newCategory = ""
                naming = true
            }
        } label: {
            Label("Add", systemImage: "plus")
        }
        .menuStyle(.button)
        .fixedSize()
    }

    // MARK: Changes

    private func open(_ item: MediaItem) {
        previewName = item.name
    }

    /// Steps from the image open now; read at press time, since the arrow shortcuts keep their first action.
    private func step(_ offset: Int) {
        guard let current = preview else { return }
        let list = shown.contains(current) ? shown : items
        guard let index = list.firstIndex(of: current), list.indices.contains(index + offset) else { return }
        open(list[index + offset])
    }

    private func trashOpen() {
        if let current = preview { trash(current) }
    }

    private func add(into category: String) {
        do {
            let count = try MediaActions.choose(into: category, root: model.mediaRoot, cardID: card.id)
            if count > 0 { added(count, to: category) }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func receive(_ providers: [NSItemProvider], into category: String) -> Bool {
        MediaActions.drop(providers, into: category, root: model.mediaRoot, cardID: card.id) { result in
            switch result {
            case .success(let count) where count > 0: added(count, to: category)
            case .success: error = "No images in what was dropped."
            case .failure(let failure): error = failure.localizedDescription
            }
        }
        return true
    }

    private func added(_ count: Int, to category: String) {
        error = nil
        notice = count == 1 ? "Added 1 image to \(category)" : "Added \(count) images to \(category)"
        undo = []
        filter = category
        previewName = nil
        changed()
    }

    /// Moves the image to the Trash. In the large view the next image (or the one before) takes its place.
    private func trash(_ item: MediaItem) {
        let list = shown.contains(item) ? shown : items
        let next = list.firstIndex(of: item).flatMap { index in
            list.indices.contains(index + 1) ? list[index + 1] : (index > 0 ? list[index - 1] : nil)
        }
        trash([item]) {
            if preview != nil { previewName = next?.name }
        }
    }

    /// Moves the images to the Trash one by one; Undo puts back every one that went.
    private func trash(_ picked: [MediaItem], then done: @escaping () -> Void = {}) {
        guard !picked.isEmpty else { return }
        Task {
            var gone: [Undo] = []
            var failure: Error?
            for item in picked {
                do {
                    gone.append(Undo(trashed: try await MediaActions.trash(item), original: item.url))
                } catch {
                    failure = error
                }
            }
            error = failure?.localizedDescription
            if !gone.isEmpty {
                notice = gone.count == 1 ? "Moved \(gone[0].original.lastPathComponent) to the Trash" : "Moved \(gone.count) images to the Trash"
                undo = gone
            }
            done()
            changed()
        }
    }

    private func putBack() {
        var left: [Undo] = []
        for entry in undo {
            do {
                try MediaActions.putBack(entry.trashed, to: entry.original)
            } catch {
                left.append(entry)
                self.error = error.localizedDescription
            }
        }
        let back = undo.count - left.count
        notice = back == 1 ? "Put back 1 image" : "Put back \(back) images"
        undo = left
        changed()
    }

    private func changed() {
        model.mediaVersion += 1
    }

    private func reload() async {
        let root = model.mediaRoot
        let id = card.id
        let found = await Task.detached(priority: .userInitiated) {
            (MediaFolder.scan(root: root, cardID: id), MediaFolder.categories(root: root, cardID: id))
        }.value
        items = found.0
        folders = found.1
        selection = selection.keeping(items)
        #if DEBUG
        // `-pickMedia`: the first three images picked, for shots of the selection bar.
        if CommandLine.arguments.contains("-pickMedia"), selection.isEmpty, items.count >= 3 {
            selection = selection.toggling(items[0]).extending(to: items[2], in: items)
        }
        #endif
    }
}
