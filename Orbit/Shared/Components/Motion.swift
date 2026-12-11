import SwiftUI

/// Shared timings and hover effects. Only transforms, opacity and small fills move, so the
/// big header glows and blurs never redraw while something animates.
enum Motion {
    static let hover = Animation.spring(response: 0.28, dampingFraction: 0.78)
    static let settle = Animation.spring(response: 0.5, dampingFraction: 0.85)
    static let draw = Animation.easeOut(duration: 0.9)
}

/// A card that lifts toward the pointer: a little bigger, a brighter rim in its accent and a soft shadow.
struct HoverLift: ViewModifier {
    var accent: Color = Theme.ink
    var cornerRadius: CGFloat = 20
    var scale: CGFloat = 1.015
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(accent.opacity(hovering ? 0.55 : 0), lineWidth: 1)
            )
            .shadow(color: accent.opacity(hovering ? 0.25 : 0), radius: hovering ? 18 : 0, y: hovering ? 8 : 0)
            .scaleEffect(hovering && !reduceMotion ? scale : 1)
            .onHover { inside in
                withAnimation(Motion.hover) { hovering = inside }
            }
    }
}

/// A row that lights up under the pointer with a faint fill.
struct HoverHighlight: ViewModifier {
    var cornerRadius: CGFloat = 10
    var strength: Double = 0.06
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Theme.ink.opacity(hovering ? strength : 0))
            )
            .onHover { inside in
                withAnimation(Motion.hover) { hovering = inside }
            }
    }
}

/// A small control that grows a touch and brightens under the pointer.
struct HoverPop: ViewModifier {
    var scale: CGFloat = 1.08
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering && !reduceMotion ? scale : 1)
            .brightness(hovering ? 0.08 : 0)
            .onHover { inside in
                withAnimation(Motion.hover) { hovering = inside }
            }
    }
}

/// A slow, steady pulse for the one thing that is happening now.
struct Breathe: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.phaseAnimator([false, true]) { view, up in
                view.scaleEffect(up ? 1.18 : 0.9).opacity(up ? 1 : 0.6)
            } animation: { _ in
                .easeInOut(duration: 1.8)
            }
        }
    }
}

/// A page fades and rises a few points into place when it opens.
struct PageEnter: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .onAppear { withAnimation(Motion.settle) { shown = true } }
    }
}

extension View {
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

    func breathe() -> some View {
        modifier(Breathe())
    }
}
