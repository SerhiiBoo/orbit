import OrbitCore
import SwiftUI

/// Shown before the first run of an action and after its command text changed:
/// the exact command and folder, and an OK that remembers this text.
struct ApprovalSheet: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let action: CardAction

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Run “\(action.title)”?").font(Theme.plain(15, .semibold))
            Text("Orbit asks before the first run of a command and again whenever it changes.")
                .font(Theme.plain(12))
                .foregroundStyle(Theme.sub)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 8) {
                field("Command", action.run)
                field("In folder", folder)
            }
            HStack {
                Spacer()
                Button("Cancel") { model.panel = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Run") { model.approveAndRun(card.id, action) }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 4)
        }
        .padding(22)
        .frame(width: 480, alignment: .leading)
        .foregroundStyle(Theme.text)
    }

    private var folder: String {
        card.repo.map { ($0 as NSString).expandingTildeInPath } ?? "–"
    }

    private func field(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased()).font(Theme.plain(10, .bold)).tracking(1.2).foregroundStyle(Theme.faint)
            Text(value)
                .font(.system(size: 12, design: .monospaced))
                .textSelection(.enabled)
                .padding(.horizontal, 10).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.ink.opacity(0.06)))
        }
    }
}
