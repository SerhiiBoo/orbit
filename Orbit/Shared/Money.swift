import Foundation
import OrbitCore

enum Money {
    /// "$8", "$1.65".
    static func text(_ value: Decimal) -> String {
        let number = NSDecimalNumber(decimal: value).doubleValue
        return number == number.rounded() ? "$\(Int(number))" : String(format: "$%.2f", number)
    }

    /// What a price adds per month, or nil for "set price".
    static func perMonth(_ price: Price) -> String? {
        price.perMonth.map(text)
    }

    /// "$99 / yr", "$25 / mo", "$0"; nil for an unknown price.
    static func label(_ price: Price) -> String? {
        switch price {
        case .monthly(let amount): "\(text(amount)) / mo"
        case .yearly(let amount): "\(text(amount)) / yr"
        case .free: "$0"
        case .unknown: nil
        }
    }
}
