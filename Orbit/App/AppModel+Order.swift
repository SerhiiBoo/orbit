import Foundation
import OrbitCore

/// The order of apps on the Overview and in the sidebar.
extension AppModel {
    /// Pinned apps in pin order, then active before resting, each newest activity first.
    /// A pin whose card is gone (or still downloading) is skipped but kept.
    var orderedCards: [Card] {
        let byID = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let pinned = pins.compactMap { byID[$0] }
        let rest = cards.filter { !pins.contains($0.id) }.sorted(by: comesFirst)
        return pinned + rest
    }

    /// The first app in the order; the Overview shows it as the big block and glows in its accent.
    var focusCard: Card? { orderedCards.first }

    /// The newest of the repo's last commit, the card's change and the last time it was opened.
    func activity(_ card: Card) -> Date {
        [repo(card.id)?.lastCommit, card.updated, store.changed[card.id], store.opened[card.id]]
            .compactMap { $0 }
            .max() ?? .distantPast
    }

    /// The sidebar keeps the order Serhii dragged; apps it hasn't seen yet join at the end
    /// in the Overview order. Activity never moves a row here.
    var sidebarCards: [Card] {
        let byID = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let placed = sidebarOrder.compactMap { byID[$0] }
        let fresh = orderedCards.filter { !sidebarOrder.contains($0.id) }
        return placed + fresh
    }

    /// Saves the sidebar order as it is shown, so apps not dragged yet stop following activity:
    /// opening an app counts as activity and would otherwise move its row.
    func settleSidebarOrder() {
        let shown = sidebarCards.map(\.id)
        let missing = sidebarOrder.filter { !shown.contains($0) }
        let order = shown + missing
        if order != sidebarOrder { setSidebarOrder(order) }
    }

    /// Moves rows within one sidebar section (active or resting) and saves the whole order.
    func moveInSidebar(_ status: CardStatus, from offsets: IndexSet, to destination: Int) {
        let all = sidebarCards
        var section = all.filter { $0.status == status }
        section.move(fromOffsets: offsets, toOffset: destination)
        var moved = section.makeIterator()
        // Rows of this section take their new order; the other section's rows stay where they are.
        let ids = all.map { card in card.status == status ? (moved.next()?.id ?? card.id) : card.id }
        // Ids of cards not loaded right now (still downloading) keep their place at the end.
        let missing = sidebarOrder.filter { id in !all.contains { $0.id == id } }
        setSidebarOrder(ids + missing)
    }

    func isPinned(_ cardID: String) -> Bool {
        pins.contains(cardID)
    }

    /// "Keep on top" adds the app after the apps already pinned; "Stop keeping on top" removes it.
    func keepOnTop(_ cardID: String, _ on: Bool) {
        let without = pins.filter { $0 != cardID }
        setPins(on ? without + [cardID] : without)
    }

    private func comesFirst(_ a: Card, _ b: Card) -> Bool {
        if a.status != b.status { return a.status == .active }
        let left = activity(a)
        let right = activity(b)
        if left != right { return left > right }
        return a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}
