import AppKit
import SwiftUI

/// The menu bar icon: a ring with a small planet, drawn as a template image so macOS tints it
/// for light and dark bars.
enum MenuBarIcon {
    /// `alert` adds a dot at the top right: a phone build expires today or tomorrow, or has expired.
    static func image(alert: Bool, size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let unit = rect.width / 18
            NSColor.black.set()
            let ring = NSBezierPath(ovalIn: NSRect(x: 2.5 * unit, y: 2.5 * unit, width: 13 * unit, height: 13 * unit))
            ring.lineWidth = 1.6 * unit
            ring.stroke()
            NSBezierPath(ovalIn: NSRect(x: 7.4 * unit, y: 7.4 * unit, width: 3.2 * unit, height: 3.2 * unit)).fill()
            // The planet sits on the ring at the lower left, clear of the alert dot.
            let offset = 6.5 * unit * 0.707
            let planet = NSRect(x: 9 * unit - offset - 2.6 * unit, y: 9 * unit - offset - 2.6 * unit, width: 5.2 * unit, height: 5.2 * unit)
            cutOut(planet.insetBy(dx: -1.2 * unit, dy: -1.2 * unit))
            NSBezierPath(ovalIn: planet).fill()
            if alert {
                let dot = NSRect(x: 12.6 * unit, y: 12.6 * unit, width: 5 * unit, height: 5 * unit)
                cutOut(dot.insetBy(dx: -1.3 * unit, dy: -1.3 * unit))
                NSBezierPath(ovalIn: dot).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Clears a round gap, so a shape drawn on top stays apart from the ring.
    private static func cutOut(_ rect: NSRect) {
        NSGraphicsContext.current?.compositingOperation = .clear
        NSBezierPath(ovalIn: rect).fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
    }
}

/// The label shown in the menu bar.
struct MenuBarLabel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let alert = model.cards.contains { card in model.headsUp(card).contains { $0.id.hasPrefix("expiry-") } }
        Image(nsImage: MenuBarIcon.image(alert: alert))
    }
}
