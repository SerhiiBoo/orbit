import SwiftUI

/// A filter capsule with a count, used by the link groups and the media categories.
struct FilterChip: View {
    let title: String
    let count: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: { withAnimation(Motion.settle) { action() } }) {
            HStack(spacing: 4) {
                Text(title).font(Theme.plain(11, .medium)).foregroundStyle(selected ? Theme.ink : Theme.sub)
                Text("\(count)").font(Theme.plain(10)).foregroundStyle(Theme.faint)
            }
            .fixedSize()
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(Capsule().fill(Theme.ink.opacity(selected ? 0.12 : 0.04)))
            .overlay(Capsule().stroke(Theme.ink.opacity(selected ? 0.14 : 0)))
        }
        .buttonStyle(.pointer)
    }
}
