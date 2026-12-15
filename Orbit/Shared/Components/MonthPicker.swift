import OrbitCore
import SwiftUI

extension Month {
    private static let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// "Dec".
    var shortName: String { Self.names[month - 1] }
    /// "Dec 2026".
    var words: String { "\(shortName) \(year)" }
}

/// A compact chip, "from Dec 2026 ⌃⌄", that opens a menu of months.
struct MonthPicker: View {
    @Binding var month: Month
    let prefix: String

    init(month: Binding<Month>, prefix: String = "from") {
        _month = month
        self.prefix = prefix
    }

    var body: some View {
        Menu {
            MonthMenuItems { month = $0 }
        } label: {
            HStack(spacing: 3) {
                Text(prefix.isEmpty ? month.words : "\(prefix) \(month.words)")
                Image(systemName: "chevron.up.chevron.down").font(Theme.plain(8))
            }
            .font(Theme.plain(11, .medium))
            .foregroundStyle(Theme.sub)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Capsule().fill(Theme.ink.opacity(0.06)))
        }
        .menuStyle(.button)
        .buttonStyle(.pointer)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// This year's months up to now, newest first, then earlier years in submenus.
struct MonthMenuItems: View {
    let pick: (Month) -> Void
    private let now = Month.current()
    private static let earlierYears = 4

    var body: some View {
        ForEach(Month(year: now.year, month: 1)?.months(to: now).reversed() ?? [now], id: \.self) { month in
            Button(month.words) { pick(month) }
        }
        ForEach(1...Self.earlierYears, id: \.self) { back in
            let year = now.year - back
            Menu(String(year)) {
                ForEach((1...12).reversed().compactMap { Month(year: year, month: $0) }, id: \.self) { month in
                    Button(month.words) { pick(month) }
                }
            }
        }
    }
}
