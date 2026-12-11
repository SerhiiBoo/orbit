#if DEBUG
import AppKit
import SwiftUI

/// Draws a view in a window far off screen and writes it as a PNG, then quits.
/// The app is `.prohibited` and the run loop is pumped by hand, so it never shows up or takes focus.
enum Snapshot {
    static let windowSize = CGSize(width: 1440, height: 900)

    /// Runs async work to the end (or the timeout) by pumping the main run loop, without `NSApp.run()`.
    @MainActor
    static func pump(timeout: TimeInterval, _ work: @escaping @MainActor () async -> Void) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let box = DoneBox()
        Task { @MainActor in
            await work()
            box.done = true
        }
        let start = Date()
        while !box.done, Date().timeIntervalSince(start) < timeout {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    @MainActor
    static func render(_ view: some View, size: CGSize, to path: String) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let dark = LaunchOptions.current.appearance != .light
        // Titled with full-size content, as the app's window, so the split view and toolbar lay out the same.
        let window = OffScreenWindow(
            contentRect: NSRect(x: -10_000, y: -10_000, width: size.width, height: size.height),
            styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false
        )
        window.titlebarAppearsTransparent = true
        window.setFrame(NSRect(x: -10_000, y: -10_000, width: size.width, height: size.height), display: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let host = NSHostingView(rootView: view)
        host.sceneBridgingOptions = [.toolbars]
        host.sizingOptions = []
        host.wantsLayer = true
        window.contentView = host
        window.orderBack(nil)
        guard window.screen == nil else {
            print("Snapshot: the window reached a screen at \(window.frame); stopped")
            exit(1)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        // The frame view also holds the toolbar, which sits outside the content view.
        let frameView = host.superview ?? host
        frameView.wantsLayer = true
        let ok = write(frameView, dark: dark, to: path)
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
        // A flipped view's layer draws with a top-left origin, the bitmap has a bottom-left one.
        if view.isFlipped {
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: 1, y: -1)
        }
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
    /// Glass also keeps an opaque white shape next to its portal; drawn flat it covers the sidebar.
    private static func glassLayers(in layer: CALayer) -> [CALayer] {
        let name = String(describing: type(of: layer))
        let isGlass = name != "SDFLayer" && ["Backdrop", "SDF", "Portal", "Chameleon"].contains { name.contains($0) }
        if isGlass { return layer.isHidden ? [] : [layer] }
        let children = layer.sublayers ?? []
        let holdsPortal = children.contains { child in
            (child.sublayers ?? []).contains { String(describing: type(of: $0)).contains("Portal") }
        }
        let shapes = holdsPortal ? children.filter { isOpaqueWhite($0) && !$0.isHidden } : []
        return shapes + children.filter { !shapes.contains($0) }.flatMap { glassLayers(in: $0) }
    }

    private static func isOpaqueWhite(_ layer: CALayer) -> Bool {
        guard let parts = layer.backgroundColor?.components, parts.count >= 2 else { return false }
        return parts.dropLast().allSatisfy { $0 > 0.99 } && (parts.last ?? 0) > 0.99
    }
}

/// AppKit moves a titled window onto a screen when it is ordered in; this one stays where it is put.
private final class OffScreenWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

@MainActor
private final class DoneBox {
    var done = false
}
#endif
