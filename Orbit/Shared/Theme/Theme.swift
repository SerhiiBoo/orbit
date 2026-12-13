import AppKit
import SwiftUI

/// Colours and type from the approved spike (`docs/spike`). The spike is dark only;
/// each colour here also has a light value so the same layout reads in light mode.
enum Theme {
    // MARK: Surfaces

    static let background = Color.dynamic(dark: 0x0C0D11, light: 0xF4F4F6)
    static let popover = Color.dynamic(dark: 0x1E2129, light: 0xFFFFFF)
    /// The ⌘K panel.
    static let palette = Color.dynamic(dark: 0x14161C, light: 0xFFFFFF)

    // MARK: Ink (white on dark, black on light)

    static let ink = Color.dynamic(dark: 0xFFFFFF, light: 0x000000)
    /// The opposite of `ink`, for text on an ink-filled capsule.
    static let inverse = Color.dynamic(dark: 0x000000, light: 0xFFFFFF)
    static let text = ink.opacity(0.94)
    static let strong = ink.opacity(0.8)
    static let state = ink.opacity(0.72)
    static let sub = ink.opacity(0.55)
    static let faint = ink.opacity(0.3)
    static let hair = ink.opacity(0.07)
    static let tileFill = ink.opacity(0.035)
    static let tileStroke = ink.opacity(0.06)

    // MARK: Signals

    /// "set price" and cap warnings.
    static let amber = Color.dynamic(dark: 0xFFC56B, light: 0xB06A00)
    /// Warning lines under the add-step field and the add-link popover.
    static let notice = Color.dynamic(dark: 0xFFE08A, light: 0x8A6A00, darkAlpha: 0.8)
    /// A phone build that no longer opens.
    static let alert = Color.dynamic(dark: 0xFF7A6B, light: 0xC0392B)
    static let notesTint = Color(hex: 0xFFE08A)
    static let confirm = Color(hex: 0x7B83FF)
    static let toggleOn = Color(hex: 0x34C759)

    // MARK: Type

    static func rounded(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func plain(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// Uppercase section label: NOW, NEXT, LATER, DEVICES, LINKS.
    static let sectionTracking: CGFloat = 1.8
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }

    /// A card's `accent: "#FF7A59"`; grey when missing or unreadable.
    init(cardAccent text: String) {
        let digits = text.trimmingCharacters(in: CharacterSet(charactersIn: "#\" "))
        if digits.count == 6, let value = UInt32(digits, radix: 16) {
            self.init(hex: value)
        } else {
            self.init(hex: 0x8E95A3)
        }
    }

    static func dynamic(dark: UInt32, light: UInt32, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light, alpha: isDark ? darkAlpha : 1)
        })
    }
}

private extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
