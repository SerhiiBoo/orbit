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
                Button {
                    onRun(action)
                } label: {
                    label(action, filled: index == 0)
                }
                .buttonStyle(.plain)
                .help(action.run)
            }
        }
    }

    private func label(_ action: CardAction, filled: Bool) -> some View {
        HStack(spacing: 7) {
            Image(systemName: ActionButtonRow.symbol(action))
            Text(action.title)
        }
        .font(Theme.plain(12, .semibold))
        .foregroundStyle(filled ? Color.black : Theme.ink)
        .padding(.horizontal, 13).padding(.vertical, 6)
        .background(Capsule().fill(filled ? accent : Theme.ink.opacity(0.08)))
    }

    static func symbol(_ action: CardAction) -> String {
        let text = (action.id + " " + action.run + " " + action.title).lowercased()
        if text.contains("testflight") { return "paperplane.fill" }
        if text.contains("phone") || text.contains("deploy") { return "iphone.gen3" }
        return "play.fill"
    }
}
