import SwiftUI

/// Done / total ring with "2/10 steps" in the middle.
struct ProgressRing: View {
    let done: Int
    let total: Int
    let accent: Color
    var size: CGFloat = 92

    var body: some View {
        let part = CGFloat(done) / CGFloat(max(total, 1))
        ZStack {
            Circle().stroke(Theme.ink.opacity(0.08), lineWidth: 7)
            Circle().trim(from: 0, to: part)
                .stroke(accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(done)/\(total)").font(Theme.rounded(20, .bold))
                Text("steps").font(Theme.plain(10)).foregroundStyle(Theme.sub)
            }
        }
        .frame(width: size, height: size)
    }
}
