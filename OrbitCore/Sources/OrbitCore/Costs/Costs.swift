import Foundation

public struct CostItem: Sendable, Equatable {
    public var name: String
    public var purpose: String
    public var price: Price
    /// Nil when the price is unknown ("set price").
    public var perMonth: Decimal?
    /// For a share: "$99 / yr ÷ 5 apps".
    public var note: String?

    public init(name: String, purpose: String, price: Price, perMonth: Decimal?, note: String? = nil) {
        self.name = name
        self.purpose = purpose
        self.price = price
        self.perMonth = perMonth
        self.note = note
    }
}

public struct AppCost: Sendable, Equatable {
    public var own: [CostItem]
    public var shares: [CostItem]
    public var perMonth: Decimal
    /// Items with no price yet.
    public var missing: Int
}

/// App cost = own services + its share of each shared service it lists.
/// Overall total = every app's own services + each shared service once.
public enum Costs {
    public static func app(_ card: Card, shared: Card?, all: [Card]) -> AppCost {
        let own = card.services.map(item)
        let shares = card.shared.compactMap { id -> CostItem? in
            guard let service = shared?.services.first(where: { $0.sharedID == id }) else { return nil }
            let users = max(1, all.filter { $0.shared.contains(id) }.count)
            let perMonth = service.price.perMonth.map { $0 / Decimal(users) }
            let note = label(service.price).map { "\($0) ÷ \(users) \(users == 1 ? "app" : "apps")" }
            return CostItem(name: service.name, purpose: service.purpose, price: service.price, perMonth: perMonth, note: note)
        }
        let items = own + shares
        return AppCost(own: own, shares: shares, perMonth: sum(items), missing: items.filter { $0.perMonth == nil }.count)
    }

    public static func total(all: [Card], shared: Card?) -> (perMonth: Decimal, missing: Int, perApp: [(Card, AppCost)], shared: [CostItem]) {
        let sharedItems = (shared?.services ?? []).map { service -> CostItem in
            let users = all.filter { card in service.sharedID.map(card.shared.contains) ?? false }.count
            var item = item(service)
            item.note = "\(users) \(users == 1 ? "app" : "apps")"
            return item
        }
        let perApp = all.map { ($0, app($0, shared: shared, all: all)) }
        let ownItems = perApp.flatMap { $0.1.own }
        let everything = ownItems + sharedItems
        return (sum(everything), everything.filter { $0.perMonth == nil }.count, perApp, sharedItems)
    }

    private static func item(_ service: ServiceLine) -> CostItem {
        CostItem(name: service.name, purpose: service.purpose, price: service.price, perMonth: service.price.perMonth)
    }

    private static func sum(_ items: [CostItem]) -> Decimal {
        items.compactMap(\.perMonth).reduce(0, +)
    }

    /// "$99 / yr", "$25 / mo", "$0"; nil for an unknown price.
    private static func label(_ price: Price) -> String? {
        switch price {
        case .monthly(let amount): "$\(Price.format(amount)) / mo"
        case .yearly(let amount): "$\(Price.format(amount)) / yr"
        case .free: "$0"
        case .unknown: nil
        }
    }
}
