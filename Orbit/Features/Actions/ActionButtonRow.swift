import OrbitCore
import SwiftUI

/// The card's actions as capsule buttons; the first one is the accent action.
struct ActionButtonRow: View {
    let actions: [CardAction]
    let accent: Color
    let onRun: (CardAction) -> Void

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(actions.enumerated()), id: \.offset) { index, action in
                if index == 0 {
                    // Accent tints turn light, so the label stays black by hand.
                    button(action, ink: .black)
                        .buttonStyle(.glassProminent)
                        .tint(accent)
                } else {
                    button(action, ink: Theme.ink)
                        .buttonStyle(.glass)
                }
            }
        }
    }

    private func button(_ action: CardAction, ink: Color) -> some View {
        Button {
            onRun(action)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: ActionButtonRow.symbol(action))
                Text(action.title)
            }
            .font(Theme.plain(12, .semibold))
            .foregroundStyle(ink)
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .help(action.run)
    }

    static func symbol(_ action: CardAction) -> String {
        let text = (action.id + " " + action.run + " " + action.title).lowercased()
        if text.contains("testflight") { return "paperplane.fill" }
        if text.contains("phone") || text.contains("deploy") { return "iphone.gen3" }
        return "play.fill"
    }
}
