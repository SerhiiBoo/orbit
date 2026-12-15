import OrbitCore
import SwiftUI

/// "Add service" under the shared services: name, price, purpose, start month and the apps that use it.
/// Saving writes the line to shared.md and the new id into each picked app's `shared:` list.
struct AddSharedService: View {
    @Environment(AppModel.self) private var model
    let shared: Card
    @State private var adding = false
    @State private var name = ""
    @State private var purpose = ""
    @State private var price = "$"
    @State private var yearly = false
    @State private var from = Month.current()
    @State private var users: Set<String> = []
    @State private var priceInvalid = false
    @FocusState private var priceFocused: Bool

    var body: some View {
        content.onAppear(perform: openDraft)
    }

    @ViewBuilder
    private var content: some View {
        if adding {
            form
        } else {
            Button { adding = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("Add service")
                }
                .font(Theme.plain(12, .medium))
                .foregroundStyle(Theme.sub)
            }
            .buttonStyle(.pointer)
            .padding(.leading, 4)
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                TextField("Service", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(save)
                AmountBox(text: $price, invalid: priceInvalid, width: 52, focused: $priceFocused, onSubmit: save, onCancel: reset)
                PeriodMenu(yearly: $yearly)
            }
            HStack(spacing: 6) {
                TextField("What it is for", text: $purpose)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(save)
                MonthPicker(month: $from)
            }
            Text("Used by").font(Theme.plain(11)).foregroundStyle(Theme.faint).padding(.top, 2)
            FlowChips(cards: model.cards, picked: users) { id in
                users = users.symmetricDifference([id])
            }
            HStack(spacing: 10) {
                Spacer()
                Button("Cancel", action: reset).buttonStyle(.pointer).foregroundStyle(Theme.faint)
                Button("Add", action: save).buttonStyle(.pointer).foregroundStyle(Theme.strong)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .font(Theme.plain(12, .medium))
        }
        .font(Theme.plain(12))
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.tileFill))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.tileStroke))
        .onExitCommand(perform: reset)
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let typed = price.trimmingCharacters(in: .whitespaces)
        let parsed: Price
        if typed.isEmpty || typed == "$" {
            parsed = .unknown
        } else if let value = PriceField.price(typed, yearly: yearly) {
            parsed = value
        } else {
            priceInvalid = true
            return
        }
        priceInvalid = false
        let id = Self.newID(for: trimmed, taken: Set(shared.services.compactMap(\.sharedID)))
        let service = ServiceLine(
            sharedID: id, name: trimmed, purpose: purpose.trimmingCharacters(in: .whitespaces), price: parsed, start: from
        )
        // Sidebar order, so the cards change in a steady order.
        let picked = model.cards.map(\.id).filter(users.contains)
        Task {
            guard await model.edit(OrbitFiles.sharedID, .addService(service)) else { return }
            for cardID in picked {
                await model.edit(cardID, .setShared(id: id, uses: true))
            }
            reset()
        }
    }

    private func reset() {
        adding = false
        name = ""
        purpose = ""
        price = "$"
        yearly = false
        from = Month.current()
        users = []
        priceInvalid = false
    }

    /// `-route shared/add` opens the form with a name typed and two apps picked.
    private func openDraft() {
        #if DEBUG
        guard LaunchOptions.current.route == "shared/add" else { return }
        adding = true
        name = "Claude"
        purpose = "Max plan for coding sessions"
        users = Set(model.cards.prefix(2).map(\.id))
        #endif
    }

    /// "Google Flow" → `google-flow`; a taken id gets `-2`, `-3`…
    static func newID(for name: String, taken: Set<String>) -> String {
        let words = name.lowercased().split { !$0.isLetter && !$0.isNumber }
        let base = words.isEmpty ? "service" : words.joined(separator: "-")
        var id = base
        var number = 2
        while taken.contains(id) {
            id = "\(base)-\(number)"
            number += 1
        }
        return id
    }
}

/// App chips that wrap onto more lines; a picked app is filled with its accent.
struct FlowChips: View {
    let cards: [Card]
    let picked: Set<String>
    let toggle: (String) -> Void

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(cards, id: \.id) { card in
                let on = picked.contains(card.id)
                Button { toggle(card.id) } label: {
                    HStack(spacing: 5) {
                        AppIconView(card: card, size: 18)
                        Text(card.name).font(Theme.plain(11, .medium)).lineLimit(1)
                        if on { Image(systemName: "checkmark").font(Theme.plain(9, .bold)) }
                    }
                    .foregroundStyle(on ? Theme.text : Theme.sub)
                    .padding(.leading, 4).padding(.trailing, 9).padding(.vertical, 3)
                    .background(Capsule().fill(on ? Color(cardAccent: card.accent).opacity(0.28) : Theme.ink.opacity(0.06)))
                    .overlay(Capsule().stroke(on ? Color(cardAccent: card.accent).opacity(0.6) : .clear))
                }
                .buttonStyle(.pointer)
            }
        }
    }
}

/// Lays children left to right and starts a new line when the next one doesn't fit.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indexes {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indexes: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = current.indexes.isEmpty ? size.width : current.width + spacing + size.width
            if needed > width, !current.indexes.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width = current.indexes.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indexes.append(index)
        }
        if !current.indexes.isEmpty { rows.append(current) }
        return rows
    }
}
