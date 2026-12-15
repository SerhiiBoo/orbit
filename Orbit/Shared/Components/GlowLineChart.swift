import Charts
import OrbitCore
import SwiftUI

/// Month costs as one smooth line with a soft glow under it: no grid, no y axis, month labels only.
struct GlowLineChart: View {
    static let violet = Color(hex: 0x8B7CF6)
    static let pink = Color(hex: 0xF472B6)

    private let points: [Point]
    private let colors: [Color]
    private let selected: Binding<Month?>?
    private let showsMonths: Bool
    private let glow: Bool
    @Environment(\.colorScheme) private var colorScheme

    init(
        values: [(Month, Decimal)], colors: [Color] = [GlowLineChart.violet, GlowLineChart.pink],
        selected: Binding<Month?>? = nil, showsMonths: Bool = true, glow: Bool = true
    ) {
        points = values.enumerated().map { index, value in
            Point(index: index, month: value.0, amount: NSDecimalNumber(decimal: value.1).doubleValue)
        }
        self.colors = colors
        self.selected = selected
        self.showsMonths = showsMonths
        self.glow = glow
    }

    var body: some View {
        ZStack {
            if glow {
                chart(width: 6).blur(radius: 10).opacity(0.8)
            }
            chart(width: 3)
                .chartXSelection(value: selectedIndex)
        }
    }

    private func chart(width: CGFloat) -> some View {
        let sharp = width < 4
        let fill = colors.first ?? Self.violet
        return Chart {
            ForEach(points) { point in
                AreaMark(x: .value("Month", point.index), y: .value("Spent", point.amount))
                    .foregroundStyle(LinearGradient(colors: [fill.opacity(sharp ? 0.32 : 0), fill.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Month", point.index), y: .value("Spent", point.amount))
                    .foregroundStyle(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .lineStyle(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
            }
            if sharp, let point = selectedPoint {
                RuleMark(x: .value("Month", point.index)).foregroundStyle(Theme.ink.opacity(0.12))
                PointMark(x: .value("Month", point.index), y: .value("Spent", point.amount))
                    .foregroundStyle((colors.last ?? Self.pink).opacity(colorScheme == .dark ? 0.25 : 0.4)).symbolSize(420)
                // A white centre vanishes on a light tile, so light mode uses dark ink.
                PointMark(x: .value("Month", point.index), y: .value("Spent", point.amount))
                    .foregroundStyle(Theme.ink).symbolSize(70)
            }
        }
        // Room at both ends for the round line caps and the first and last month labels.
        .chartXScale(domain: 0...max(1, points.count - 1), range: .plotDimension(startPadding: 10, endPadding: 10))
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(preset: .aligned, values: labelIndexes) { value in
                AxisValueLabel {
                    Text(label(value.as(Int.self) ?? 0)).font(Theme.plain(10, .medium)).foregroundStyle(Theme.faint)
                }
            }
        }
        .chartXAxis(showsMonths ? .visible : .hidden)
    }

    private var selectedPoint: Point? {
        guard let month = selected?.wrappedValue else { return nil }
        return points.first { $0.month == month }
    }

    /// The chart picks an index; the caller keeps a month.
    private var selectedIndex: Binding<Int?> {
        Binding(
            get: { selectedPoint?.index },
            set: { index in
                guard let selected, let index, points.indices.contains(index) else { return }
                selected.wrappedValue = points[index].month
            }
        )
    }

    /// Every month up to a year of points, then every third.
    private var labelIndexes: [Int] {
        let step = points.count <= 12 ? 1 : 3
        return Array(stride(from: 0, to: points.count, by: step))
    }

    /// "Mar"; January gets its year ("Jan '26") when the line spans more than one year.
    private func label(_ index: Int) -> String {
        guard points.indices.contains(index) else { return "" }
        let month = points[index].month
        let spansYears = points.first?.month.year != points.last?.month.year
        return month.month == 1 && spansYears ? "\(month.shortName) '\(String(format: "%02d", month.year % 100))" : month.shortName
    }

    private struct Point: Identifiable {
        let index: Int
        let month: Month
        let amount: Double
        var id: Int { index }
    }
}
