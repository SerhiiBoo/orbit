import OrbitCore
import SwiftUI

/// Person or sparkles glyph with the owner word, as on the app page cards.
struct OwnerGlyph: View {
    let owner: Owner
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: OwnerGlyph.symbol(owner))
            Text(owner.rawValue)
        }
        .font(Theme.plain(size, .semibold))
        .foregroundStyle(owner == .you ? Theme.ink : Theme.sub)
    }

    static func symbol(_ owner: Owner) -> String {
        owner == .you ? "person.fill" : "sparkles"
    }
}

/// you / agents switch used in the add-step field and the step popover.
struct OwnerSwitch: View {
    @Binding var owner: Owner

    var body: some View {
        HStack(spacing: 6) {
            segment(.you)
            segment(.agents)
        }
    }

    private func segment(_ value: Owner) -> some View {
        Button {
            owner = value
        } label: {
            Segment(title: value.rawValue, icon: OwnerGlyph.symbol(value), on: owner == value)
        }
        .buttonStyle(.pointer)
    }
}

struct Segment: View {
    let title: String
    let icon: String
    let on: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
            Text(title)
        }
        .font(Theme.plain(11, .semibold))
        .foregroundStyle(on ? Theme.inverse : Theme.sub)
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(Capsule().fill(on ? Theme.ink.opacity(0.9) : Theme.ink.opacity(0.06)))
    }
}
