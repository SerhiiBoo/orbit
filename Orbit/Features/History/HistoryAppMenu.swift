import SwiftUI

/// A chip, "All apps ⌃⌄", that narrows the Cost history page to one app.
struct HistoryAppMenu: View {
    let lines: [HistoryLine]
    @Binding var selection: String?

    var body: some View {
        let picked = lines.first { $0.id == selection }
        Menu {
            Button("All apps") { pick(nil) }
            Divider()
            ForEach(lines) { line in
                Button(line.name) { pick(line.id) }
            }
        } label: {
            HStack(spacing: 7) {
                if let picked {
                    RoundedRectangle(cornerRadius: 3).fill(picked.color).frame(width: 10, height: 10)
                }
                Text(picked?.name ?? "All apps")
                Image(systemName: "chevron.up.chevron.down").font(Theme.plain(9))
            }
            .font(Theme.plain(13, .semibold))
            .foregroundStyle(picked == nil ? Theme.sub : Theme.text)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(Theme.ink.opacity(0.05)))
            .overlay(Capsule().stroke(Theme.hair))
        }
        .menuStyle(.button)
        .buttonStyle(.pointer)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Show app")
    }

    private func pick(_ id: String?) {
        withAnimation(Motion.settle) { selection = id }
    }
}
