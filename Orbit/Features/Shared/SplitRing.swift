import SwiftUI

/// A ring cut into one arc per app, each in the app's accent and as long as its share; the total sits inside.
struct SplitRing: View {
    struct Part {
        let color: Color
        let value: Double
    }

    let parts: [Part]
    let total: String
    let suffix: String
    var size: CGFloat = 132
    var lineWidth: CGFloat = 9
    @State private var shown = false

    var body: some View {
        let sum = max(parts.map(\.value).reduce(0, +), 0.0001)
        let gap = parts.count > 1 ? 0.012 : 0
        ZStack {
            Circle().stroke(Theme.ink.opacity(0.08), lineWidth: lineWidth)
            ForEach(Array(arcs(sum: sum).enumerated()), id: \.offset) { _, arc in
                Circle()
                    .trim(from: arc.start, to: shown ? max(arc.start, arc.end - gap) : arc.start)
                    .stroke(arc.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .shadow(color: arc.color.opacity(0.55), radius: 8)
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text(total).font(Theme.rounded(22, .bold)).contentTransition(.numericText())
                Text(suffix).font(Theme.plain(10)).foregroundStyle(Theme.sub)
            }
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(Motion.draw.delay(0.05)) { shown = true } }
    }

    private func arcs(sum: Double) -> [(start: Double, end: Double, color: Color)] {
        var start = 0.0
        return parts.map { part in
            let end = start + part.value / sum
            defer { start = end }
            return (start, end, part.color)
        }
    }
}
