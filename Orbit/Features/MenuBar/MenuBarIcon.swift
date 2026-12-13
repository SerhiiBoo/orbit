import AppKit
import SwiftUI

/// The menu bar icon: a heavy O with the planet as a hole in its stroke, drawn as a template image
/// so macOS tints it for light and dark bars.
enum MenuBarIcon {
    /// `alert` adds a dot at the top right: a phone build expires today or tomorrow, or has expired.
    static func image(alert: Bool, size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let unit = rect.width / 18
            NSColor.black.set()
            let ring = NSBezierPath(ovalIn: NSRect(x: 3.4 * unit, y: 3.4 * unit, width: 11.2 * unit, height: 11.2 * unit))
            ring.lineWidth = 3.4 * unit
            ring.stroke()
            // The planet sits in the stroke at the lower left.
            let offset = 5.6 * unit * 0.707
            let hole = NSPoint(x: 9 * unit - offset, y: 9 * unit - offset)
            cut(NSRect(x: hole.x - 1.4 * unit, y: hole.y - 1.4 * unit, width: 2.8 * unit, height: 2.8 * unit))
            if alert {
                let dot = NSRect(x: 12.7 * unit, y: 12.7 * unit, width: 5 * unit, height: 5 * unit)
                cut(dot.insetBy(dx: -1.3 * unit, dy: -1.3 * unit))
                NSBezierPath(ovalIn: dot).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func cut(_ rect: NSRect) {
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
