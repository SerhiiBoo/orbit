import OrbitCore
import SwiftUI

/// "Since you looked" under the Now card: the summary, then up to three log lines.
struct SinceLooked: View {
    let card: Card
    let accent: Color
    let lines: [LogLine]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title: "Since you looked", color: accent)
            if lines.isEmpty {
                Text("Nothing new").font(Theme.plain(13)).foregroundStyle(Theme.faint)
            }
            // Apple's on-device model sums the lines up; marked so it never reads as Serhii's own text.
            if let summary = SinceSummaries.shared.summary(app: card.name, lines: lines) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "sparkles").font(Theme.plain(11)).foregroundStyle(accent)
                    Text(summary).font(Theme.plain(14, .semibold)).foregroundStyle(Theme.strong).lineLimit(2)
                }
                .help(summary + "\nSummary by Apple Intelligence on this Mac")
                .transition(.opacity)
            }
            ForEach(Array(lines.prefix(3).enumerated()), id: \.offset) { index, line in
                Text(line.text).font(Theme.plain(13)).foregroundStyle(Theme.sub).lineLimit(1)
                    .staggerIn(index + 3, step: 0.12, rise: 0, grow: 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
