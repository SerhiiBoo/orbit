import OrbitCore
import SwiftUI

/// The Now card when every step is done. The card itself is the way to add the next step.
struct AllDoneCard: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let accent: Color
    /// The small Overview version: no counts line.
    var compact = false

    var body: some View {
        Button(action: addNext) {
            VStack(alignment: .leading, spacing: compact ? 6 : 12) {
                HStack {
                    // The app page already labels the column "Now".
                    if compact {
                        Text("NOW").font(Theme.plain(9, .bold)).tracking(Theme.sectionTracking).foregroundStyle(accent)
                    }
                    Spacer()
                    ZStack {
                        PulseGlow(color: accent, radius: compact ? 20 : 28)
                        Circle().fill(accent).frame(width: compact ? 18 : 24, height: compact ? 18 : 24)
                        Image(systemName: "checkmark").font(.system(size: compact ? 8 : 11, weight: .heavy)).foregroundStyle(.black)
                    }
                }
                Text("All clear").font(Theme.rounded(compact ? 19 : 26, .semibold))
                if !compact {
                    Text("\(card.doneSteps.count) steps done. What's next?")
                        .font(Theme.plain(13)).foregroundStyle(Theme.sub)
                }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("Add the next step")
                }
                .font(Theme.plain(compact ? 12 : 13, .semibold))
                .padding(.horizontal, 12).padding(.vertical, compact ? 5 : 7)
                .background(Capsule().fill(accent.opacity(0.25)))
                .overlay(Capsule().stroke(accent.opacity(0.5)))
            }
            .padding(compact ? 12 : 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: compact ? 14 : 22).fill(
                LinearGradient(colors: [accent.opacity(0.3), accent.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)
            ))
            .overlay(RoundedRectangle(cornerRadius: compact ? 14 : 22).stroke(accent.opacity(0.45)))
            .contentShape(RoundedRectangle(cornerRadius: compact ? 14 : 22))
        }
        .buttonStyle(.pointer)
        .hoverLift(accent: accent, cornerRadius: compact ? 14 : 22, scale: 1.02)
    }

    private func addNext() {
        if model.route.cardID != card.id { model.route = .app(card.id) }
        model.draft = ""
        model.panel = .addStep
    }
}
