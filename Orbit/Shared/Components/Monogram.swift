import OrbitCore
import SwiftUI

/// Coloured letter or symbol tile for a link or service. No brand logos.
struct Monogram: View {
    let name: String
    var size: CGFloat = 22

    var body: some View {
        let style = Monogram.style(for: name)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28).fill(style.color.opacity(0.2))
            if let symbol = style.symbol {
                Image(systemName: symbol).font(.system(size: size * 0.5, weight: .bold))
            } else {
                Text(style.letters).font(Theme.rounded(size * 0.42, .heavy))
            }
        }
        .foregroundStyle(style.color)
        .frame(width: size, height: size)
    }

    /// The key for a link: its title, with the host for links whose title says nothing.
    static func key(_ link: CardLink) -> String {
        link.title + " " + (link.url.host() ?? "")
    }

    static func style(for raw: String) -> (letters: String, symbol: String?, color: Color) {
        let name = raw.lowercased()
        if name.contains("supabase") { return ("Sb", nil, Color(hex: 0x3ECF8E)) }
        if name.contains("cloudflare") || name.contains("turnstile") { return ("Cf", nil, Color(hex: 0xF38020)) }
        if name.contains("app store") || name.contains("business") { return ("", "apple.logo", Color(hex: 0x4DA3FF)) }
        if name.contains("apple developer") || name.contains("identifiers") || name.contains("certificates") {
            return ("", "apple.logo", Color(hex: 0xA0A8B8))
        }
        if name.contains("cloudkit") || name.contains("icloud") { return ("", "icloud.fill", Color(hex: 0x5AC8FA)) }
        // Before the ".app" domain rule, which "developer.apple.com" would also match.
        if name.contains("apple.com") { return ("", "apple.logo", Color(hex: 0xA0A8B8)) }
        if name.contains("posthog") { return ("Ph", nil, Color(hex: 0xF9BD2B)) }
        if name.contains("resend") { return ("Rs", nil, Color.dynamic(dark: 0xFFFFFF, light: 0x3A3F4B)) }
        if name.contains("github") || name.contains("repo") {
            return ("", "chevron.left.forwardslash.chevron.right", Color(hex: 0xB9C2CF))
        }
        if name.contains("anthropic") { return ("An", nil, Color(hex: 0xD97757)) }
        if name.contains("google") { return ("G", nil, Color(hex: 0x6EA2FF)) }
        if name.contains("revenuecat") { return ("Rc", nil, Color(hex: 0xF25A5A)) }
        if name.contains("weather") || name.contains("meteo") { return ("", "cloud.sun.fill", Color(hex: 0x8FD3FF)) }
        if ["claude.ai", "artifact", "canvas", "design", "mockup", "map", "prototype", "gallery", "roadmap"].contains(where: name.contains) {
            return ("", "square.on.square", Color(hex: 0xC59BFF))
        }
        if ["domain", ".app", "site", "privacy", "support"].contains(where: name.contains) {
            return ("", "globe", Color(hex: 0x7EE0C3))
        }
        if ["brain", "note", "plan", "spec", "checklist"].contains(where: name.contains) {
            return ("", "doc.text", Color(hex: 0xD9D3C4))
        }
        return (String(raw.prefix(2)), nil, Color(hex: 0xB07CFF))
    }
}

/// A link title cut for small labels: "Supabase project (EU)" → "Supabase project".
func shortTitle(_ title: String) -> String {
    let cut = title.components(separatedBy: " (").first ?? title
    return cut.count > 18 ? String(cut.prefix(17)) + "…" : cut
}
