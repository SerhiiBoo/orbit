import Foundation

/// A whole calendar month, written `YYYY-MM` in cards and logs.
public struct Month: Sendable, Hashable, Comparable {
    public let year: Int
    /// 1 to 12.
    public let month: Int

    public init?(year: Int, month: Int) {
        guard (1...12).contains(month), (0...9999).contains(year) else { return nil }
        self.year = year
        self.month = month
    }

    /// Reads exactly `YYYY-MM`, nothing around it.
    public init?(text: String) {
        let characters = Array(text)
        guard characters.count == 7, characters[4] == "-",
              characters.enumerated().allSatisfy({ $0.offset == 4 || ($0.element.isASCII && $0.element.isNumber) }),
              let year = Int(String(characters[0..<4])), let month = Int(String(characters[5..<7])) else { return nil }
        self.init(year: year, month: month)
    }

    public var text: String {
        String(format: "%04d-%02d", year, month)
    }

    public func adding(_ months: Int) -> Month {
        let index = year * 12 + (month - 1) + months
        let newYear = index >= 0 ? index / 12 : (index - 11) / 12
        return Month(unchecked: newYear, index - newYear * 12 + 1)
    }

    public static func current(_ date: Date = .now) -> Month {
        let parts = Calendar.current.dateComponents([.year, .month], from: date)
        return Month(unchecked: parts.year ?? 1970, parts.month ?? 1)
    }

    /// Every month from this one through `end`; empty when `end` is earlier.
    public func months(to end: Month) -> [Month] {
        guard self <= end else { return [] }
        let count = (end.year - year) * 12 + (end.month - month)
        return (0...count).map { adding($0) }
    }

    public static func < (lhs: Month, rhs: Month) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }

    private init(unchecked year: Int, _ month: Int) {
        self.year = year
        self.month = month
    }
}

/// A price that applied until (not including) `until`.
public struct PricePeriod: Sendable, Equatable {
    public var price: Price
    public var until: Month

    public init(price: Price, until: Month) {
        self.price = price
        self.until = until
    }
}
