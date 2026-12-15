import OrbitCore
import SwiftUI

/// One app on the Cost history page: spent so far, this year's part and a glow line in the app's colour.
struct HistoryAppCard: View {
    let line: HistoryLine
    /// The page's months, so every card's line spans the same time.
    let months: [Month]
    let now: Month
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 3).fill(line.color).frame(width: 10, height: 10)
                    Text(line.name).font(Theme.plain(12.5, .semibold)).foregroundStyle(Theme.sub).lineLimit(1)
                }
                Text(Money.text(line.total)).font(Theme.rounded(24, .bold))
                Text("\(String(now.year)) · \(Money.text(line.sum(now.adding(1 - now.month)...now)))")
                    .font(Theme.plain(11)).foregroundStyle(Theme.faint)
                GlowLineChart(values: months.map { ($0, line.amount($0)) }, colors: [line.color], showsMonths: false)
                    .frame(height: 58)
                    .padding(.top, 6)
                    .allowsHitTesting(false)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.tileFill))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.tileStroke))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.pointer)
        .help("Open \(line.name)")
    }
}
