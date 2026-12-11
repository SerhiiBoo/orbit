#if DEBUG
import AppKit
import SwiftUI

/// Draws a view in a window far off screen and writes it as a PNG, then quits.
/// The app is `.prohibited` and the run loop is pumped by hand, so it never shows up or takes focus.
enum Snapshot {
    static let windowSize = CGSize(width: 1440, height: 900)

    @MainActor
    static func render(_ view: some View, size: CGSize, to path: String) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let dark = LaunchOptions.current.appearance != .light
        let window = NSWindow(
            contentRect: NSRect(x: -10_000, y: -10_000, width: size.width, height: size.height),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.wantsLayer = true
        window.contentView = host
        window.orderBack(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        let ok = write(host, dark: dark, to: path)
        exit(ok ? 0 : 1)
    }

    @MainActor
    private static func write(_ view: NSView, dark: Bool, to path: String) -> Bool {
        let scale: CGFloat = 2
        let size = view.bounds.size
        guard let layer = view.layer,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                  bitsPerComponent: 8, bytesPerRow: 0, space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            print("Snapshot: no layer or context")
            return false
        }
        context.scaleBy(x: scale, y: scale)
        // Window chrome and glass don't draw off screen, so start from the window colour.
        context.setFillColor(dark ? CGColor(gray: 0.12, alpha: 1) : CGColor(gray: 0.97, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        // CALayer draws with a top-left origin, the bitmap has a bottom-left one.
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        // A visible glass layer stops render(in:) from drawing the rest of its column.
        let glass = glassLayers(in: layer)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glass.forEach { $0.isHidden = true }
        layer.render(in: context)
        glass.forEach { $0.isHidden = false }
        CATransaction.commit()
        guard let image = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            print("Snapshot: PNG encoding failed")
            return false
        }
        do {
            try png.write(to: URL(filePath: path))
            print("Snapshot written to \(path)")
            return true
        } catch {
            print("Snapshot failed: \(error.localizedDescription)")
            return false
        }
    }

    /// Visible backdrop, SDF and portal layers. `SDFLayer` itself is kept: it also holds glass icons.
    private static func glassLayers(in layer: CALayer) -> [CALayer] {
        let name = String(describing: type(of: layer))
        let isGlass = name != "SDFLayer" && ["Backdrop", "SDF", "Portal", "Chameleon"].contains { name.contains($0) }
        if isGlass { return layer.isHidden ? [] : [layer] }
        return (layer.sublayers ?? []).flatMap { glassLayers(in: $0) }
    }
}
#endif
