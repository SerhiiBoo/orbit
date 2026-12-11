import SwiftUI

/// Soft accent light behind a page header.
struct Glow: View {
    let color: Color
    var radius: CGFloat = 420

    var body: some View {
        RadialGradient(colors: [color.opacity(0.35), color.opacity(0)], center: .center, startRadius: 0, endRadius: radius)
            .frame(width: radius * 2, height: radius * 2)
            .allowsHitTesting(false)
    }
}
