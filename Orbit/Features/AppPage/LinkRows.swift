import OrbitCore
import SwiftUI

/// Links two to a row, each with its icon, title and address.
struct LinkRows: View {
    let links: [CardLink]
    var columns = 2

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 2) {
            ForEach(Array(links.enumerated()), id: \.offset) { index, link in
                LinkRow(link: link).staggerIn(index + 4, step: 0.025, rise: 4, grow: 0.98)
            }
        }
    }
}

/// Every link of the card, pinned first, in the order the page shows them; drag a row to reorder.
/// Each move writes the new order to the card at once.
struct AllLinksPopover: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var pinned: [CardLink]
    @State private var rest: [CardLink]

    init(card: Card) {
        self.card = card
        let pinned = card.pinnedLinks
        _pinned = State(initialValue: pinned)
        _rest = State(initialValue: card.links.filter { link in !pinned.contains { $0.url == link.url } })
    }

    var body: some View {
        PopoverContent(width: 440, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Links").font(Theme.plain(15, .semibold))
                    Text("\(pinned.count + rest.count)").font(Theme.plain(12)).foregroundStyle(Theme.faint)
                    Spacer()
                    Text("Drag to reorder").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                }
                List {
                    if !pinned.isEmpty {
                        Section("Pinned") {
                            ForEach(pinned, id: \.url) { LinkRow(link: $0) }
                                .onMove { from, to in
                                    pinned.move(fromOffsets: from, toOffset: to)
                                    save()
                                }
                        }
                    }
                    if !rest.isEmpty {
                        Section("More") {
                            ForEach(rest, id: \.url) { LinkRow(link: $0) }
                                .onMove { from, to in
                                    rest.move(fromOffsets: from, toOffset: to)
                                    save()
                                }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .frame(height: min(CGFloat(pinned.count + rest.count) * 46 + 70, 560))
                HStack {
                    Spacer()
                    Button { model.panel = nil } label: { Pill(title: "Done", filled: true) }
                        .buttonStyle(.pointer)
                        .keyboardShortcut(.defaultAction)
                    Button("") { model.panel = nil }.keyboardShortcut(.cancelAction).hidden()
                }
            }
        }
    }

    private func save() {
        let order = (pinned + rest).map(\.url)
        Task { await model.edit(card.id, .setLinkOrder(order)) }
    }
}

/// One link as an icon, its title and its address.
struct LinkRow: View {
    let link: CardLink

    var body: some View {
        SafeLinkButton(url: link.url) {
            HStack(spacing: 9) {
                Monogram(name: Monogram.key(link), size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(link.title).font(Theme.plain(12, .semibold)).foregroundStyle(Theme.ink)
                    Text(SafeLink.address(link.url)).font(Theme.plain(10.5)).foregroundStyle(Theme.faint)
                        .truncationMode(.middle)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(6)
            .contentShape(Rectangle())
            .hoverHighlight(cornerRadius: 9)
        }
        .buttonStyle(.plain)
        .help(link.url.absoluteString)
        .contextMenu { CategoryMenu(link: link) }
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
