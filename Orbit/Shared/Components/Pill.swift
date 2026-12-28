import SwiftUI

/// Capsule button label: filled (accent with dark text, or ink with inverse text) or quiet (faint fill).
struct Pill: View {
    let title: String
    var icon: String?
    var filled = false
    var accent: Color?
    var size: CGFloat = 13

    var body: some View {
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon) }
            Text(title)
        }
        .font(Theme.plain(size, .semibold))
        .foregroundStyle(filled ? (accent == nil ? Theme.inverse : Color.black) : Theme.ink)
        .padding(.horizontal, size + 1).padding(.vertical, size * 0.6)
        .background(Capsule().fill(filled ? accent ?? Theme.ink : Theme.ink.opacity(0.08)))
    }
}

/// NOW / NEXT / LATER style label with an optional trailing note.
struct SectionLabel: View {
    let title: String
    var color: Color = Theme.faint
    var size: CGFloat = 11
    var trailing: String?

    var body: some View {
        HStack {
            Text(title.uppercased()).font(Theme.plain(size, .bold)).tracking(Theme.sectionTracking).foregroundStyle(color)
            Spacer()
            if let trailing { Text(trailing).font(Theme.plain(11)).foregroundStyle(Theme.faint) }
        }
    }
}

/// Open circle that ticks a step.
struct TickCircle: View {
    var size: CGFloat = 20
    var lineWidth: CGFloat = 2
    var color: Color = Theme.ink.opacity(0.35)
    let action: () -> Void
    @Environment(\.pageScrolling) private var scrolling
    @State private var hovering = false
    @State private var ticked = false

    private static let reach: CGFloat = 8
    private static let target: CGFloat = 32
    private var verticalReach: CGFloat { max(0, (Self.target - size) / 2) }

    var body: some View {
        Button {
            // The circle fills and pops first, then the step moves to done.
            withAnimation(.spring(response: 0.25, dampingFraction: 0.55)) { ticked = true }
            Task {
                try? await Task.sleep(for: .milliseconds(260))
                action()
                ticked = false
            }
        } label: {
            ZStack {
                Circle().fill(Theme.ink.opacity(ticked ? 0.9 : (hovering ? 0.12 : 0)))
                Circle().stroke(hovering || ticked ? Theme.ink.opacity(0.8) : color, lineWidth: lineWidth)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.5, weight: .heavy))
                    .foregroundStyle(ticked ? Theme.inverse : Theme.ink.opacity(0.7))
                    .opacity(hovering || ticked ? 1 : 0)
                    .scaleEffect(ticked ? 1.1 : (hovering ? 0.9 : 0.5))
            }
            .frame(width: size, height: size)
            .scaleEffect(ticked ? 1.2 : 1)
            // The click area reaches past the small circle without moving the row's layout.
            // It stays inside the row padding and the gap before the title.
            .padding(.horizontal, Self.reach)
            .padding(.vertical, verticalReach)
            .contentShape(Rectangle())
            .padding(.horizontal, -Self.reach)
            .padding(.vertical, -verticalReach)
        }
        .buttonStyle(.pointer)
        .onHover { inside in hoverChange(inside, scrolling: scrolling) { hovering = $0 } }
        .help("Mark done")
    }
}

/// Popover body as drawn in the spike. Native popovers bring their own background,
/// so this only adds the padding and width; snapshots draw the box around it.
struct PopoverContent<Content: View>: View {
    let width: CGFloat
    var padding: CGFloat = 18
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(padding)
            .frame(width: width, alignment: .leading)
            .foregroundStyle(Theme.text)
    }
}

/// The spike's popover box, drawn around popover content in off-screen snapshots,
/// where native popover windows don't draw.
struct PopoverBox: ViewModifier {
    var radius: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius).fill(Theme.popover))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(Theme.ink.opacity(0.16)))
            .shadow(color: .black.opacity(0.6), radius: 30, y: 14)
    }
}
