import Foundation

/// A yearly service about to charge again. Starts hold only a month, so there is no day.
public struct Renewal: Sendable, Equatable {
    public var name: String
    public var month: Month
    public var amount: Decimal

    public init(name: String, month: Month, amount: Decimal) {
        self.name = name
        self.month = month
        self.amount = amount
    }

    /// Shown from the month before: the charge can come on the 1st, so the renewal month alone may be too late.
    public static let leadMonths = 1

    /// The services that renew in `now` or within the lead, soonest first.
    public static func upcoming(_ services: [ServiceLine], now: Month) -> [Renewal] {
        services.compactMap { service -> Renewal? in
            guard let month = service.nextAnniversary(from: now), month <= now.adding(leadMonths),
                  case .yearly(let amount) = service.price(in: month), amount > 0 else { return nil }
            return Renewal(name: service.name, month: month, amount: amount)
        }
        .sorted { ($0.month, $0.name) < ($1.month, $1.name) }
    }
}

extension ServiceLine {
    /// The first whole year after the start that is `now` or later. The start month itself is the purchase.
    /// Price changes don't move it.
    func nextAnniversary(from now: Month) -> Month? {
        guard let start else { return nil }
        let passed = (now.year - start.year) * 12 + (now.month - start.month)
        let years = max(1, (passed + 11) / 12)
        return start.adding(years * 12)
    }
}
