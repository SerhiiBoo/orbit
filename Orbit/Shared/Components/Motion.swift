import SwiftUI

/// Shared timings and hover effects. Only transforms, opacity and small fills move, so the
/// big header glows and blurs never redraw while something animates.
enum Motion {
    static let hover = Animation.spring(response: 0.28, dampingFraction: 0.78)
    static let settle = Animation.spring(response: 0.5, dampingFraction: 0.85)
    static let draw = Animation.easeOut(duration: 0.5)
}

extension EnvironmentValues {
    /// True while the page scrolls. A quick scroll slides many rows under a still pointer, and each
    /// would start its hover animation, so hover effects wait until the scroll stops.
    @Entry var pageScrolling = false
}

/// Sets `pageScrolling` for a scroll view's content from its scroll phase. Kept in its own modifier,
/// so a scroll starting or stopping doesn't rebuild the page.
struct PauseHoverWhileScrolling: ViewModifier {
    @State private var scrolling = false

    func body(content: Content) -> some View {
        content
            .environment(\.pageScrolling, scrolling)
            .onScrollPhaseChange { _, phase in
                let moving = phase != .idle
                if moving != scrolling { scrolling = moving }
            }
    }
}

/// Hover changes for the effects below: while the page scrolls only "pointer left" counts, without animation.
func hoverChange(_ inside: Bool, scrolling: Bool, _ set: (Bool) -> Void) {
    if scrolling {
        if !inside { set(false) }
    } else {
        withAnimation(Motion.hover) { set(inside) }
    }
}

/// A card that lifts toward the pointer: a little bigger, a brighter rim in its accent and a soft shadow.
struct HoverLift: ViewModifier {
    var accent: Color = Theme.ink
    var cornerRadius: CGFloat = 20
    var scale: CGFloat = 1.015
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageScrolling) private var scrolling
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(accent.opacity(hovering ? 0.55 : 0), lineWidth: 1)
            )
            // A soft light in the accent spreads around the card, only while the pointer is on it.
            .shadow(color: accent.opacity(hovering ? 0.45 : 0), radius: hovering ? 26 : 0)
            .shadow(color: .black.opacity(hovering ? 0.3 : 0), radius: hovering ? 12 : 0, y: hovering ? 6 : 0)
            .scaleEffect(hovering && !reduceMotion ? scale : 1)
            .pointerStyle(.link)
            .onHover { inside in
                hoverChange(inside, scrolling: scrolling) { hovering = $0 }
            }
    }
}

/// A row that lights up under the pointer with a faint fill.
struct HoverHighlight: ViewModifier {
    var cornerRadius: CGFloat = 10
    var strength: Double = 0.06
    @Environment(\.pageScrolling) private var scrolling
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Theme.ink.opacity(hovering ? strength : 0))
            )
            .pointerStyle(.link)
            .onHover { inside in
                hoverChange(inside, scrolling: scrolling) { hovering = $0 }
            }
    }
}

/// A small control that grows a touch and brightens under the pointer.
struct HoverPop: ViewModifier {
    var scale: CGFloat = 1.08
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageScrolling) private var scrolling
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering && !reduceMotion ? scale : 1)
            .brightness(hovering ? 0.08 : 0)
            .pointerStyle(.link)
            .onHover { inside in
                hoverChange(inside, scrolling: scrolling) { hovering = $0 }
            }
    }
}

/// The plain button look with a pointing-hand cursor; every clickable thing in Orbit uses it.
struct PointerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .pointerStyle(.link)
    }
}

extension ButtonStyle where Self == PointerButtonStyle {
    static var pointer: PointerButtonStyle { PointerButtonStyle() }
}

/// A page fades and rises a few points into place when it opens.
struct PageEnter: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Snapshots draw once after a fixed wait, so they start settled; a slow first frame caught the fade.
    @State private var shown = LaunchOptions.current.snapshotPath != nil

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .onAppear { withAnimation(Motion.settle) { shown = true } }
    }
}

/// Items in a row or list arrive one after another: each fades, rises and grows a little into place.
struct StaggerIn: ViewModifier {
    let index: Int
    var step: Double = 0.045
    var rise: CGFloat = 8
    var grow: CGFloat = 0.96
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : rise)
            .scaleEffect(shown || reduceMotion ? 1 : grow)
            .onAppear {
                withAnimation(Motion.settle.delay(Double(min(index, 12)) * step)) { shown = true }
            }
    }
}

extension View {
    func staggerIn(_ index: Int, step: Double = 0.045, rise: CGFloat = 8, grow: CGFloat = 0.96) -> some View {
        modifier(StaggerIn(index: index, step: step, rise: rise, grow: grow))
    }

    func pageEnter() -> some View {
        modifier(PageEnter())
    }

    func hoverLift(accent: Color = Theme.ink, cornerRadius: CGFloat = 20, scale: CGFloat = 1.015) -> some View {
        modifier(HoverLift(accent: accent, cornerRadius: cornerRadius, scale: scale))
    }

    func hoverHighlight(cornerRadius: CGFloat = 10, strength: Double = 0.06) -> some View {
        modifier(HoverHighlight(cornerRadius: cornerRadius, strength: strength))
    }

    func hoverPop(scale: CGFloat = 1.08) -> some View {
        modifier(HoverPop(scale: scale))
    }
}
