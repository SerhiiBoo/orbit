import OrbitCore
import SwiftUI

/// A price being typed: amount, per month or per year, and the month it applies from.
/// Enter saves, Escape cancels.
struct PriceField: View {
    let onSave: (Price, Month) -> Void
    let onCancel: () -> Void
    /// "from" for a price change; "started" when the service has no start yet, since the pick becomes its start.
    let monthPrefix: String
    @State private var text: String
    @State private var yearly: Bool
    @State private var from = Month.current()
    @State private var invalid = false
    @FocusState private var focused: Bool

    init(
        price: Price, draft: String? = nil, monthPrefix: String = "from",
        onSave: @escaping (Price, Month) -> Void, onCancel: @escaping () -> Void
    ) {
        self.onSave = onSave
        self.onCancel = onCancel
        self.monthPrefix = monthPrefix
        let draft = draft.map { $0.hasPrefix("$") ? $0 : "$" + $0 }
        switch price {
        case .monthly(let amount): _text = State(initialValue: draft ?? Money.text(amount)); _yearly = State(initialValue: false)
        case .yearly(let amount): _text = State(initialValue: draft ?? Money.text(amount)); _yearly = State(initialValue: true)
        case .free: _text = State(initialValue: draft ?? "$0"); _yearly = State(initialValue: false)
        case .unknown: _text = State(initialValue: draft ?? "$"); _yearly = State(initialValue: false)
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            AmountBox(text: $text, invalid: invalid, width: 40, focused: $focused, onSubmit: save, onCancel: onCancel)
            PeriodMenu(yearly: $yearly)
            MonthPicker(month: $from, prefix: monthPrefix)
        }
        .onAppear { focused = true }
    }

    private func save() {
        guard let price = PriceField.price(text, yearly: yearly) else {
            invalid = true
            return
        }
        onSave(price, from)
    }

    /// "$25", "25", "9.99"; nil for anything else or a negative number.
    static func amount(_ text: String) -> Decimal? {
        let digits = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "$", with: "")
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              digits.filter({ $0 == "." }).count <= 1 else { return nil }
        return Decimal(string: digits, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// The typed amount as a price: $0 is free. Nil when the text isn't an amount.
    static func price(_ text: String, yearly: Bool) -> Price? {
        guard let amount = amount(text) else { return nil }
        return amount == 0 ? .free : (yearly ? .yearly(amount) : .monthly(amount))
    }
}

/// A bill being typed: amount and month. Enter saves, Escape cancels.
struct BillField: View {
    let onSave: (Decimal, Month) -> Void
    let onCancel: () -> Void
    @State private var text = "$"
    @State private var month = Month.current()
    @State private var invalid = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            AmountBox(text: $text, invalid: invalid, width: 52, focused: $focused, onSubmit: save, onCancel: onCancel)
            MonthPicker(month: $month, prefix: "")
        }
        .onAppear { focused = true }
    }

    private func save() {
        guard let amount = PriceField.amount(text) else {
            invalid = true
            return
        }
        onSave(amount, month)
    }
}

/// The small boxed amount field the price, bill and add-service fields share.
struct AmountBox: View {
    @Binding var text: String
    var invalid = false
    let width: CGFloat
    var focused: FocusState<Bool>.Binding
    var onSubmit: () -> Void = {}
    var onCancel: () -> Void = {}

    var body: some View {
        TextField("$0", text: $text)
            .textFieldStyle(.plain)
            .font(Theme.rounded(13, .semibold))
            .frame(width: width)
            .focused(focused)
            .onSubmit(onSubmit)
            .onExitCommand(perform: onCancel)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 7).fill(Theme.ink.opacity(0.1)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(invalid ? Theme.amber : Theme.ink.opacity(0.4)))
    }
}

/// "/ mo ⌃⌄": per month or per year.
struct PeriodMenu: View {
    @Binding var yearly: Bool

    var body: some View {
        Menu {
            Button("per month") { yearly = false }
            Button("per year") { yearly = true }
        } label: {
            HStack(spacing: 3) {
                Text(yearly ? "/ yr" : "/ mo")
                Image(systemName: "chevron.up.chevron.down").font(Theme.plain(8))
            }
            .font(Theme.plain(11, .medium))
            .foregroundStyle(Theme.sub)
        }
        .menuStyle(.button)
        .buttonStyle(.pointer)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}
