import OrbitCore
import SwiftUI

/// The app page's Media line: a few small previews that open the media sheet. With no images yet,
/// the empty tile itself is the add action, and images dropped on it go to "Unsorted".
struct MediaRow: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var items: [MediaItem] = []
    @State private var dropping = false
    private static let shownCount = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                SectionLabel(title: "Media")
                if !items.isEmpty {
                    Button { model.panel = .media(preview: nil) } label: {
                        Text("all \(items.count)").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                    }
                    .buttonStyle(.pointer)
                }
            }
            if items.isEmpty { emptyTile } else { strip }
        }
        // Images dropped anywhere on the line go to "Unsorted"; the sheet opens to show them.
        .onDrop(of: [.fileURL, .image], isTargeted: $dropping) { providers in
            MediaActions.drop(providers, into: MediaFolder.unsorted, root: model.mediaRoot, cardID: card.id) { result in
                if case .failure(let error) = result { model.editError = error.localizedDescription }
                model.mediaVersion += 1
                if case .success(let count) = result, count > 0 { model.panel = .media(preview: nil) }
            }
            return true
        }
        .task(id: "\(card.id)|\(model.mediaVersion)") { items = await MediaRow.scan(model.mediaRoot, card.id) }
    }

    private var strip: some View {
        HStack(spacing: 8) {
            ForEach(items.prefix(MediaRow.shownCount)) { item in
                MediaThumb(item: item, maxPixel: 160)
                    .frame(width: 48, height: 48)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Theme.tileFill))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.tileStroke))
                    .contentShape(Rectangle())
                    .onTapGesture { model.panel = .media(preview: item.name) }
                    .pointerStyle(.link)
                    .help(item.name + " · " + item.sizeText)
            }
            if items.count > MediaRow.shownCount {
                Text("+\(items.count - MediaRow.shownCount)")
                    .font(Theme.plain(11, .medium)).foregroundStyle(Theme.sub)
                    .frame(width: 48, height: 48)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Theme.tileFill))
                    .contentShape(Rectangle())
                    .onTapGesture { model.panel = .media(preview: nil) }
                    .pointerStyle(.link)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.ink.opacity(dropping ? 0.08 : 0)))
        .padding(-4)
    }

    private var emptyTile: some View {
        HStack(spacing: 8) {
            Image(systemName: "photo.badge.plus").font(Theme.plain(13))
            Text("Add images").font(Theme.plain(12, .medium))
        }
        .foregroundStyle(Theme.faint)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.ink.opacity(dropping ? 0.08 : 0.03)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.ink.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture { model.panel = .media(preview: nil) }
        .pointerStyle(.link)
    }

    static func scan(_ root: URL, _ cardID: String) async -> [MediaItem] {
        await Task.detached(priority: .userInitiated) { MediaFolder.scan(root: root, cardID: cardID) }.value
    }
}
