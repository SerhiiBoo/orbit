import Foundation
import OrbitCore
import SwiftUI

/// How costs are shown everywhere: per month or per year. Serhii's view choice, never written to cards.
enum CostPeriod: String, CaseIterable {
    case month
    case year

    static let key = "orbit.costPeriod"

    /// "/ mo", "/ yr".
    var suffix: String { self == .month ? "/ mo" : "/ yr" }
    /// "per month", "per year".
    var words: String { self == .month ? "per month" : "per year" }
    /// "Monthly", "Yearly".
    var title: String { self == .month ? "Monthly" : "Yearly" }

    /// A monthly figure in this period.
    func value(_ perMonth: Decimal) -> Decimal {
        self == .month ? perMonth : perMonth * 12
    }
}

enum Money {
    /// "$8", "$1.65".
    static func text(_ value: Decimal) -> String {
        let number = NSDecimalNumber(decimal: value).doubleValue
        return number == number.rounded() ? "$\(Int(number))" : String(format: "$%.2f", number)
    }

    /// A monthly figure shown in the chosen period: "$0.67" or "$8".
    static func text(_ perMonth: Decimal, _ period: CostPeriod) -> String {
        text(period.value(perMonth))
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

    /// "$8 / yr as set" when the price was set in the other period than the one shown; nil otherwise.
    static func asSet(_ price: Price, shown period: CostPeriod) -> String? {
        switch (price, period) {
        case (.yearly(let amount), .month): "\(text(amount)) / yr as set"
        case (.monthly(let amount), .year): "\(text(amount)) / mo as set"
        default: nil
        }
    }
}

/// Monthly | Yearly; switches every cost figure in Orbit.
struct PeriodSwitch: View {
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    @Namespace private var selection

    /// A quiet capsule in Orbit's own look; the system segmented control turned the accent blue.
    var body: some View {
        HStack(spacing: 2) {
            ForEach(CostPeriod.allCases, id: \.self) { option in
                Button {
                    withAnimation(Motion.hover) { period = option }
                } label: {
                    Text(option.title)
                        .font(Theme.plain(11, period == option ? .semibold : .regular))
                        .foregroundStyle(period == option ? Theme.ink : Theme.sub)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background {
                            if period == option {
                                Capsule().fill(Theme.ink.opacity(0.13))
                                    .matchedGeometryEffect(id: "period", in: selection)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.pointer)
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.ink.opacity(0.05)))
        .overlay(Capsule().stroke(Theme.hair))
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Show costs")
    }
}
