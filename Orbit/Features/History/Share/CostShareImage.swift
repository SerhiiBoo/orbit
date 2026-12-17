import OrbitCore
import SwiftUI

/// The layouts a share image can take. Sizes are points; the image is drawn at 2×.
enum CostShareLook: CaseIterable, Sendable {
    /// Line on the left, split on the right (1200 × 675).
    case wide
    /// Portrait: figure, line, then the split (960 × 1200).
    case card

    var size: CGSize {
        switch self {
        case .wide: CGSize(width: 600, height: 338)
        case .card: CGSize(width: 480, height: 600)
        }
    }

    /// The share menu's item: "Wide image…".
    var menuTitle: String {
        switch self {
        case .wide: "Wide image…"
        case .card: "Portrait image…"
        }
    }

    /// Added to the file name, so both images of one view can sit in one folder.
    var fileSuffix: String {
        switch self {
        case .wide: "wide"
        case .card: "portrait"
        }
    }
}

/// A cost breakdown drawn as a picture to share. Always dark, with fixed colours, so it looks the same
/// whatever the Mac's appearance.
struct CostShareImage: View {
    let content: CostShareContent
    let look: CostShareLook

    private static let background = Color(hex: 0x0C0D11)
    private static let text = Color.white.opacity(0.94)
    private static let sub = Color.white.opacity(0.55)

    var body: some View {
        Group {
            switch look {
            case .wide: wide
            case .card: card
            }
        }
        .padding(look == .wide ? 30 : 36)
        .frame(width: look.size.width, height: look.size.height, alignment: .topLeading)
        .background(backdrop)
        .environment(\.colorScheme, .dark)
    }

    // MARK: Looks

    private var wide: some View {
        HStack(alignment: .top, spacing: 30) {
            VStack(alignment: .leading, spacing: 4) {
                titleRow
                figure(size: 40)
                line.frame(maxHeight: .infinity)
            }
            VStack(alignment: .leading, spacing: 12) {
                mark.frame(maxWidth: .infinity, alignment: .trailing)
                split(rowFont: 12)
            }
            .frame(width: 200)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                titleRow
                Spacer()
                mark
            }
            figure(size: 52)
            line.frame(height: 150).padding(.vertical, 10)
            split(rowFont: 13)
            Spacer(minLength: 0)
        }
    }

    // MARK: Parts

    private var titleRow: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                if let accent = content.accent {
                    RoundedRectangle(cornerRadius: 3).fill(accent).frame(width: 11, height: 11)
                }
                Text(content.title).font(Theme.plain(15, .semibold)).foregroundStyle(Self.text)
            }
            Text(content.period).font(Theme.plain(12)).foregroundStyle(Self.sub)
        }
    }

    private func figure(size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Money.text(content.total)).font(Theme.rounded(size, .bold)).foregroundStyle(Self.text)
            if let average = content.average {
                Text("\(Money.text(average)) per month on average").font(Theme.plain(12, .medium)).foregroundStyle(Self.sub)
            }
        }
        .padding(.top, 10)
    }

    private var line: some View {
        GlowLineChart(
            values: content.chart.map { ($0.month, $0.amount) },
            colors: content.accent.map { [$0] } ?? [GlowLineChart.violet, GlowLineChart.pink],
            selected: content.highlight.map { Binding<Month?>.constant($0) }
        )
    }

    private func split(rowFont: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(content.splitTitle).font(Theme.plain(12, .semibold)).foregroundStyle(Self.sub)
            ShareBar(rows: content.rows, total: content.total).frame(height: 10)
            rowList(font: rowFont)
        }
    }

    private func rowList(font: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(content.rows) { row in
                HStack(spacing: 9) {
                    RoundedRectangle(cornerRadius: 3).fill(row.color).frame(width: 10, height: 10)
                    Text(row.name).font(Theme.plain(font, .medium)).foregroundStyle(Self.text).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(Money.text(row.amount)).font(Theme.rounded(font, .semibold)).foregroundStyle(Self.text)
                }
            }
        }
    }

    /// The app's name for the image's corner, so a shared picture says where it came from.
    private var mark: some View {
        HStack(spacing: 5) {
            Circle().stroke(Self.sub, lineWidth: 2.5).frame(width: 11, height: 11)
            Text("Orbit").font(Theme.rounded(12, .semibold))
        }
        .foregroundStyle(Self.sub)
    }

    private var backdrop: some View {
        ZStack(alignment: .topLeading) {
            Self.background
            Glow(color: GlowLineChart.violet, radius: look.size.width * 0.7)
                .offset(x: -look.size.width * 0.55, y: -look.size.width * 0.75)
            Glow(color: content.accent ?? GlowLineChart.pink, radius: look.size.width * 0.6)
                .offset(x: look.size.width * 0.35, y: look.size.height * 0.4)
                .opacity(0.6)
        }
        .clipped()
    }
}

/// The split as one segmented capsule; every part gets a minimum so small ones stay visible.
private struct ShareBar: View {
    let rows: [CostShareContent.Row]
    let total: Decimal

    private static let gap: CGFloat = 3
    private static let minSegment: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            let room = geo.size.width - Self.gap * CGFloat(max(0, rows.count - 1)) - Self.minSegment * CGFloat(rows.count)
            HStack(spacing: Self.gap) {
                ForEach(rows) { row in
                    Capsule().fill(row.color)
                        .frame(width: Self.minSegment + max(0, room) * shareOf(row.amount, total))
                }
            }
        }
    }
}

private func shareOf(_ amount: Decimal, _ total: Decimal) -> Double {
    guard total > 0 else { return 0 }
    return NSDecimalNumber(decimal: amount / total).doubleValue
}
