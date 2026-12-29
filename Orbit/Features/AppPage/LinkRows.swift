import OrbitCore
import SwiftUI

/// Links two to a row, each with its icon, title and address.
struct LinkRows: View {
    let links: [CardLink]
    var columns = 2
    /// The app whose links these are, so they can be pinned; nil on the Shared page, which shows no pins.
    var card: Card?

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 2) {
            ForEach(Array(links.enumerated()), id: \.offset) { index, link in
                LinkRow(link: link, card: card).staggerIn(index + 4, step: 0.025, rise: 4, grow: 0.98)
            }
        }
    }
}

/// Every link of the card, pinned first, two to a row. Drag a link onto another to put it there;
/// each move writes the new order to the card at once. Pinned links stay ahead of the rest.
struct AllLinksPopover: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var links: [CardLink]
    @State private var target: URL?

    init(card: Card) {
        self.card = card
        _links = State(initialValue: Self.ordered(card))
    }

    private static func ordered(_ card: Card) -> [CardLink] {
        let pinned = card.pinnedLinks
        return pinned + card.links.filter { link in !pinned.contains { $0.url == link.url } }
    }

    private var pinnedURLs: Set<URL> { Set(card.links.filter(\.pinned).map(\.url)) }

    var body: some View {
        PopoverContent(width: 560, padding: 22) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Links").font(Theme.rounded(20, .semibold))
                    Spacer()
                    Text("\(links.count)").font(Theme.plain(14)).foregroundStyle(Theme.faint)
                }
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 6) {
                        ForEach(links, id: \.url) { link in
                            LinkRow(link: link, card: card, large: true, pinned: link.pinned)
                                .overlay(alignment: .leading) {
                                    if target == link.url {
                                        Capsule().fill(Color.accentColor).frame(width: 3).padding(.vertical, 6).offset(x: -6)
                                    }
                                }
                                .draggable(link.url.absoluteString)
                                .dropDestination(for: String.self) { items, _ in
                                    move(items.first, before: link)
                                } isTargeted: { inside in
                                    target = inside ? link.url : (target == link.url ? nil : target)
                                }
                        }
                    }
                    .padding(.horizontal, -6)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 520)
                .fixedSize(horizontal: false, vertical: true)
                SheetFooter(hint: "Drag a link onto another to move it there", primary: "Done") { model.panel = nil }
            }
        }
        // Only when a pin changed: a drag has already put the links in their new order.
        .onChange(of: pinnedURLs) {
            withAnimation(Motion.settle) { links = Self.ordered(card) }
        }
    }

    /// Puts the dragged link where `target` is, keeps pinned links first, and saves the order.
    private func move(_ dragged: String?, before target: CardLink) -> Bool {
        guard let dragged, let from = links.firstIndex(where: { $0.url.absoluteString == dragged }),
              let to = links.firstIndex(where: { $0.url == target.url }), from != to else { return false }
        var moved = links
        let link = moved.remove(at: from)
        moved.insert(link, at: to)
        withAnimation(Motion.settle) {
            links = moved.filter(\.pinned) + moved.filter { !$0.pinned }
            self.target = nil
        }
        let order = links.map(\.url)
        Task { await model.edit(card.id, .setLinkOrder(order)) }
        return true
    }
}

/// One link as an icon, its title and its address.
struct LinkRow: View {
    let link: CardLink
    var card: Card?
    /// The bigger rows of the links sheet.
    var large = false
    var pinned = false

    var body: some View {
        SafeLinkButton(url: link.url) {
            HStack(spacing: large ? 12 : 9) {
                Monogram(name: Monogram.key(link), size: large ? 34 : 26)
                VStack(alignment: .leading, spacing: large ? 2 : 1) {
                    HStack(spacing: 5) {
                        Text(link.title).font(Theme.plain(large ? 14 : 12, .semibold)).foregroundStyle(Theme.ink)
                        if pinned {
                            Image(systemName: "pin.fill").font(Theme.plain(9)).foregroundStyle(Theme.faint)
                        }
                    }
                    Text(SafeLink.address(link.url)).font(Theme.plain(large ? 11.5 : 10.5)).foregroundStyle(Theme.faint)
                        .truncationMode(.middle)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(large ? 8 : 6)
            .contentShape(Rectangle())
            .hoverHighlight(cornerRadius: 9)
        }
        .buttonStyle(.plain)
        .help(link.url.absoluteString)
        .contextMenu {
            if let card { PinMenu(card: card, link: link) }
            CategoryMenu(link: link)
        }
    }
}

/// Right-click a link: pin it or take its pin off. With six pinned, the item names the link that loses its pin.
struct PinMenu: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let link: CardLink

    var body: some View {
        if link.pinned {
            Button("Unpin", systemImage: "pin.slash") { set(false) }
        } else {
            Button(title, systemImage: "pin") { set(true) }
        }
    }

    private var title: String {
        let losing = model.pinsLosing(card).map(\.title)
        return losing.isEmpty ? "Pin" : "Pin instead of \(losing.joined(separator: " and "))"
    }

    private func set(_ pinned: Bool) {
        Task { await model.setPinned(card.id, url: link.url, pinned) }
    }
}

/// Right-click a link: move it to another group, or give it back to the automatic one.
struct CategoryMenu: View {
    let link: CardLink

    var body: some View {
        let categories = LinkCategories.shared
        let current = categories.category(link)
        Menu("Group") {
            ForEach(LinkCategory.allCases, id: \.self) { category in
                Button {
                    categories.choose(category, for: link)
                } label: {
                    if category == current {
                        Label(category.title, systemImage: "checkmark")
                    } else {
                        Text(category.title)
                    }
                }
            }
            if categories.isChosen(link) {
                Divider()
                Button("Automatic") { categories.choose(nil, for: link) }
            }
        }
    }
}
