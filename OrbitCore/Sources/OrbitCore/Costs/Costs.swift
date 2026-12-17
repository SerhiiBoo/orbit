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
    /// `commits` holds each card's commits per month, for services split by work.
    public static func app(_ card: Card, shared: Card?, all: [Card], commits: WorkCommits = [:]) -> AppCost {
        let own = running(card.services).map(item)
        let shares = unique(card.shared).compactMap { id -> CostItem? in
            guard let service = shared?.services.first(where: { $0.sharedID == id }) else { return missingShared(id) }
            guard running([service]).count == 1 else { return nil }
            let listing = all.filter { $0.shared.contains(id) }
            if service.splitByWork, let part = WorkSplit.lastYearPart(card.id, of: listing.map(\.id), commits: commits) {
                return CostItem(
                    name: service.name, purpose: service.purpose, price: service.price,
                    perMonth: service.price.perMonth.map { $0 * part }, note: "split by work · \(WorkSplit.percent(part)) here"
                )
            }
            let users = max(1, listing.count)
            let perMonth = service.price.perMonth.map { $0 / Decimal(users) }
            let note = label(service.price).map { "\($0) ÷ \(users) \(users == 1 ? "app" : "apps")" }
            return CostItem(name: service.name, purpose: service.purpose, price: service.price, perMonth: perMonth, note: note)
        }
        let items = own + shares
        return AppCost(own: own, shares: shares, perMonth: sum(items), missing: items.filter { $0.perMonth == nil }.count)
    }

    public static func total(
        all: [Card], shared: Card?, commits: WorkCommits = [:]
    ) -> (perMonth: Decimal, missing: Int, perApp: [(Card, AppCost)], shared: [CostItem]) {
        let services = shared?.services ?? []
        let listed = running(services).map { service -> CostItem in
            let users = all.filter { card in service.sharedID.map(card.shared.contains) ?? false }.count
            var item = item(service)
            item.note = appCount(users) + (service.splitByWork ? " · split by work" : "")
            return item
        }
        let knownIDs = Set(services.compactMap(\.sharedID))
        let unlisted = unique(all.flatMap(\.shared)).filter { !knownIDs.contains($0) }.map { id -> CostItem in
            var item = missingShared(id)
            item.note = appCount(all.filter { $0.shared.contains(id) }.count)
            return item
        }
        let sharedItems = listed + unlisted
        let perApp = all.map { ($0, app($0, shared: shared, all: all, commits: commits)) }
        let ownItems = perApp.flatMap { $0.1.own }
        let everything = ownItems + sharedItems
        return (sum(everything), everything.filter { $0.perMonth == nil }.count, perApp, sharedItems)
    }

    /// A per-month amount for display, rounded to cents: "$8.25", "$2.50", "$25".
    /// Sums use the exact amounts; round only what is shown.
    public static func displayPerMonth(_ amount: Decimal) -> String {
        let cents = NSDecimalNumber(decimal: amount).rounding(accordingToBehavior: NSDecimalNumberHandler(
            roundingMode: .plain, scale: 2, raiseOnExactness: false, raiseOnOverflow: false,
            raiseOnUnderflow: false, raiseOnDivideByZero: false
        ))
        let whole = cents.rounding(accordingToBehavior: NSDecimalNumberHandler(
            roundingMode: .down, scale: 0, raiseOnExactness: false, raiseOnOverflow: false,
            raiseOnUnderflow: false, raiseOnDivideByZero: false
        ))
        if cents == whole { return "$" + whole.stringValue }
        return "$" + String(format: "%.2f", cents.doubleValue)
    }

    /// A service stopped this month or earlier no longer costs anything per month.
    private static func running(_ services: [ServiceLine]) -> [ServiceLine] {
        let now = Month.current()
        return services.filter { $0.stopped.map { $0 > now } ?? true }
    }

    private static func item(_ service: ServiceLine) -> CostItem {
        CostItem(name: service.name, purpose: service.purpose, price: service.price, perMonth: service.price.perMonth)
    }

    /// A card lists a shared id that shared.md doesn't have: shown by its id, with no price.
    private static func missingShared(_ id: String) -> CostItem {
        CostItem(name: id, purpose: "", price: .unknown, perMonth: nil)
    }

    private static func unique(_ ids: [String]) -> [String] {
        var seen: Set<String> = []
        return ids.filter { seen.insert($0).inserted }
    }

    private static func appCount(_ users: Int) -> String {
        "\(users) \(users == 1 ? "app" : "apps")"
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
