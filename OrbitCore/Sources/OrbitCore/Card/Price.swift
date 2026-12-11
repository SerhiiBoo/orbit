import Foundation

public enum Price: Sendable, Equatable {
    case monthly(Decimal)
    case yearly(Decimal)
    case free
    case unknown

    /// Parses `$25/mo`, `$99/yr`, `$0` and `?`. Any other text is `.unknown` and shows as "set price".
    public init(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("$") else {
            self = .unknown
            return
        }
        var number = String(trimmed.dropFirst())
        var period: String?
        for suffix in ["/mo", "/yr"] where number.hasSuffix(suffix) {
            period = suffix
            number = String(number.dropLast(suffix.count))
        }
        guard let amount = Price.decimal(number) else {
            self = .unknown
            return
        }
        switch period {
        case "/mo": self = .monthly(amount)
        case "/yr": self = .yearly(amount)
        default: self = amount == 0 ? .free : .unknown
        }
    }

    public var perMonth: Decimal? {
        switch self {
        case .monthly(let amount): amount
        case .yearly(let amount): amount / 12
        case .free: 0
        case .unknown: nil
        }
    }

    /// The text written into a card.
    public var text: String {
        switch self {
        case .monthly(let amount): "$\(Price.format(amount))/mo"
        case .yearly(let amount): "$\(Price.format(amount))/yr"
        case .free: "$0"
        case .unknown: "?"
        }
    }

    static func format(_ amount: Decimal) -> String {
        NSDecimalNumber(decimal: amount).stringValue
    }

    private static func decimal(_ text: String) -> Decimal? {
        // Only plain numbers: Decimal(string:) would accept "20 bucks" as 20.
        guard !text.isEmpty, text.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) else { return nil }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }
}
