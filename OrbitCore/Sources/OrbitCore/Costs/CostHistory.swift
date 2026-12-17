import Foundation

/// What one service cost, month by month.
public struct ServiceMonths: Sendable, Equatable {
    public var name: String
    public var sharedID: String?
    /// Months with a known amount (plan or bill), $0 included.
    public var amounts: [Month: Decimal]
    public var total: Decimal
    /// A bill key that matches no service ("<name> · bills only").
    public var billsOnly: Bool

    public init(name: String, sharedID: String? = nil, amounts: [Month: Decimal], billsOnly: Bool = false) {
        self.name = name
        self.sharedID = sharedID
        self.amounts = amounts
        self.total = amounts.values.reduce(0, +)
        self.billsOnly = billsOnly
    }
}

/// What one app (or the shared services) cost, month by month.
public struct AppHistory: Sendable, Equatable {
    public var cardID: String
    /// The first month with a cost or a bill; nil when there is none.
    public var first: Month?
    /// Every month from `first` through the end month, $0 included.
    public var months: [Month: Decimal]
    public var services: [ServiceMonths]
    public var total: Decimal

    public init(cardID: String, first: Month?, months: [Month: Decimal], services: [ServiceMonths]) {
        self.cardID = cardID
        self.first = first
        self.months = months
        self.services = services
        self.total = months.values.reduce(0, +)
    }

    public func sum(_ range: ClosedRange<Month>) -> Decimal {
        months.filter { range.contains($0.key) }.values.reduce(0, +)
    }
}

/// Month costs from service lines and bills. Computed, never stored.
public enum CostHistory {
    /// The app's own services plus its share of each shared service it lists.
    /// A service split by work splits each month by that month's commits among the active apps;
    /// a month where none of them has a commit splits equally.
    public static func app(
        _ card: Card, shared: Card?, all: [Card], bills: [String: [Bill]], through: Month, commits: WorkCommits = [:]
    ) -> AppHistory {
        let sharedServices = shared?.services ?? []
        let own = ownRows(card.services, bills: bills[card.id] ?? [], through: through)
        let shares = unique(card.shared).compactMap { id -> ServiceMonths? in
            let service = sharedServices.first { $0.sharedID == id }
            let whole = amounts(service, bills: billMonths(bills[OrbitFiles.sharedID] ?? [], key: id), through: through)
            let users = all.filter { $0.shared.contains(id) }
            var split: [Month: Decimal] = [:]
            for (month, amount) in whole where isActive(card, in: month, shared: sharedServices) {
                let active = users.filter { isActive($0, in: month, shared: sharedServices) }
                if service?.splitByWork == true,
                   let part = WorkSplit.part(card.id, of: active.map(\.id), commits: commits, months: [month]) {
                    split[month] = amount * part
                } else {
                    split[month] = amount / Decimal(max(1, active.count))
                }
            }
            return split.isEmpty && service == nil ? nil : ServiceMonths(name: service?.name ?? id, sharedID: id, amounts: split)
        }
        return history(card.id, own + shares, through: through)
    }

    /// One history per app that spent anything.
    public static func all(
        cards: [Card], shared: Card?, bills: [String: [Bill]], through: Month, commits: WorkCommits = [:]
    ) -> [AppHistory] {
        cards.map { app($0, shared: shared, all: cards, bills: bills, through: through, commits: commits) }.filter { $0.total != 0 }
    }

    /// Each shared service counted once, under the card id `shared`.
    public static func shared(_ shared: Card?, all: [Card], bills: [String: [Bill]], through: Month) -> AppHistory {
        let services = shared?.services ?? []
        let logged = bills[OrbitFiles.sharedID] ?? []
        var rows = services.map { service in
            let own = service.sharedID.map { billMonths(logged, key: $0) } ?? [:]
            return ServiceMonths(name: service.name, sharedID: service.sharedID, amounts: amounts(service, bills: own, through: through))
        }
        let known = Set(services.compactMap(\.sharedID))
        for key in unique(logged.map(\.key)) where !known.contains(key) {
            rows.append(ServiceMonths(name: key, sharedID: key, amounts: amounts(nil, bills: billMonths(logged, key: key), through: through), billsOnly: true))
        }
        return history(OrbitFiles.sharedID, rows, through: through)
    }

    // MARK: Rows

    private static func ownRows(_ services: [ServiceLine], bills: [Bill], through: Month) -> [ServiceMonths] {
        var claimed: Set<String> = []
        var rows = services.map { service -> ServiceMonths in
            // Bills match by name; with two services of one name, the first takes them.
            let logged = claimed.insert(service.name).inserted ? billMonths(bills, key: service.name) : [:]
            return ServiceMonths(name: service.name, amounts: amounts(service, bills: logged, through: through))
        }
        let names = Set(services.map(\.name))
        for key in unique(bills.map(\.key)) where !names.contains(key) {
            rows.append(ServiceMonths(name: key, amounts: amounts(nil, bills: billMonths(bills, key: key), through: through), billsOnly: true))
        }
        return rows
    }

    private static func history(_ cardID: String, _ rows: [ServiceMonths], through: Month) -> AppHistory {
        let first = rows.flatMap(\.amounts.keys).min()
        var months: [Month: Decimal] = [:]
        for month in first?.months(to: through) ?? [] {
            months[month] = rows.reduce(0) { $0 + ($1.amounts[month] ?? 0) }
        }
        return AppHistory(cardID: cardID, first: first, months: months, services: rows)
    }

    /// Plan amounts from the service's start through `through`, with a bill replacing the plan in its month.
    private static func amounts(_ service: ServiceLine?, bills: [Month: Decimal], through: Month) -> [Month: Decimal] {
        var result: [Month: Decimal] = [:]
        if let service, let start = service.start {
            for month in start.months(to: through) {
                if let amount = planAmount(service, in: month) { result[month] = amount }
            }
        }
        for (month, amount) in bills where month <= through {
            result[month] = amount
        }
        return result
    }

    /// Two bills for one month add up.
    private static func billMonths(_ bills: [Bill], key: String) -> [Month: Decimal] {
        bills.filter { $0.key == key }.reduce(into: [:]) { $0[$1.month, default: 0] += $1.amount }
    }

    /// A yearly price charges in the month it started, then every 12 months; a price change restarts the cycle.
    private static func planAmount(_ service: ServiceLine, in month: Month) -> Decimal? {
        guard let start = service.start, let price = service.price(in: month) else { return nil }
        switch price {
        case .monthly(let amount): return amount
        case .free: return 0
        case .unknown: return nil
        case .yearly(let amount):
            let index = service.earlier.firstIndex { month < $0.until }
            let previous = index.map { $0 > 0 ? service.earlier[$0 - 1].until : start } ?? service.earlier.last?.until ?? start
            let cycleStart = max(start, previous)
            return distance(cycleStart, month) % 12 == 0 ? amount : 0
        }
    }

    // MARK: Active apps

    /// An app is active from its earliest own start (else its shared services' earliest start)
    /// until every own service is stopped.
    private static func isActive(_ card: Card, in month: Month, shared: [ServiceLine]) -> Bool {
        let ownStart = card.services.compactMap(\.start).min()
        let sharedStart = shared.filter { $0.sharedID.map(card.shared.contains) ?? false }.compactMap(\.start).min()
        guard let start = ownStart ?? sharedStart, month >= start else { return false }
        let stops = card.services.map(\.stopped)
        guard !stops.isEmpty, !stops.contains(nil) else { return true }
        return stops.compactMap { $0 }.contains { month < $0 }
    }

    private static func distance(_ from: Month, _ to: Month) -> Int {
        (to.year - from.year) * 12 + (to.month - from.month)
    }

    private static func unique(_ values: [String]) -> [String] {
        var seen: Set<String> = []
        return values.filter { seen.insert($0).inserted }
    }
}
