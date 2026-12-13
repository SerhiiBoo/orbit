import AppKit
import SwiftUI

/// A soft light that slowly breathes. Core Animation runs the pulse in the render server, so the
/// SwiftUI window isn't redrawn every frame (a SwiftUI pulse kept Orbit at ~25% CPU while idle).
struct PulseGlow: View {
    let color: Color
    var radius: CGFloat
    /// A filled circle instead of a fading light (the sidebar's "updated" dot).
    var solid = false

    var body: some View {
        Group {
            if PulseGlow.isSnapshot {
                // Off-screen snapshots don't draw AppKit views; show the light at rest.
                if solid {
                    Circle().fill(color)
                } else {
                    Glow(color: color, radius: radius)
                }
            } else {
                PulseLayerView(color: NSColor(color), solid: solid)
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .allowsHitTesting(false)
    }

    private static var isSnapshot: Bool {
        #if DEBUG
        LaunchOptions.current.snapshotPath != nil
        #else
        false
        #endif
    }
}

private struct PulseLayerView: NSViewRepresentable {
    let color: NSColor
    let solid: Bool

    func makeNSView(context: Context) -> PulseNSView {
        PulseNSView()
    }

    func updateNSView(_ view: PulseNSView, context: Context) {
        view.configure(color: color, solid: solid)
    }
}

private final class PulseNSView: NSView {
    private let pulse = CAGradientLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(pulse)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pulse.frame = bounds
        pulse.cornerRadius = bounds.width / 2
        CATransaction.commit()
    }

    func configure(color: NSColor, solid: Bool) {
        pulse.type = solid ? .axial : .radial
        pulse.startPoint = solid ? .zero : CGPoint(x: 0.5, y: 0.5)
        pulse.endPoint = solid ? CGPoint(x: 1, y: 1) : CGPoint(x: 1, y: 1)
        pulse.colors = solid
            ? [color.cgColor, color.cgColor]
            : [color.withAlphaComponent(color.alphaComponent * 0.35).cgColor, color.withAlphaComponent(0).cgColor]
        guard pulse.animation(forKey: "breathe") == nil,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.9
        scale.toValue = 1.18
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.6
        fade.toValue = 1
        let group = CAAnimationGroup()
        group.animations = [scale, fade]
        group.duration = 1.8
        group.autoreverses = true
        group.repeatCount = .infinity
        group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        group.isRemovedOnCompletion = false
        pulse.add(group, forKey: "breathe")
    }
}
