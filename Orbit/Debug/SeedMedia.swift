#if DEBUG
import AppKit
import OrbitCore
import ImageIO
import UniformTypeIdentifiers

/// `-seed` media: plain drawn images at real store sizes in a scratch folder, never `~/brain/media`.
@MainActor
enum SeedMedia {
    static let folder = URL(filePath: SeedFolder.scratchRoot + "orbit-seed-media")

    private struct Sample {
        let category: String
        let name: String
        let width: Int
        let height: Int
        let hue: CGFloat
    }

    private static let vivi: [Sample] = [
        Sample(category: "Screenshots", name: "store-6.9-01-home.png", width: 1320, height: 2868, hue: 0.08),
        Sample(category: "Screenshots", name: "store-6.9-02-walk.png", width: 1320, height: 2868, hue: 0.12),
        Sample(category: "Screenshots", name: "store-6.9-03-wrapped.png", width: 1320, height: 2868, hue: 0.9),
        Sample(category: "Screenshots", name: "store-ipad-01-home.png", width: 2064, height: 2752, hue: 0.55),
        Sample(category: "Icons", name: "icon-1024.png", width: 1024, height: 1024, hue: 0.07),
        Sample(category: "Icons", name: "icon-dark-1024.png", width: 1024, height: 1024, hue: 0.62),
        Sample(category: "Promo", name: "og-card.png", width: 1200, height: 630, hue: 0.33),
        Sample(category: "Social", name: "launch-square.png", width: 1080, height: 1080, hue: 0.8),
        Sample(category: "Social", name: "story-launch.png", width: 1080, height: 1920, hue: 0.45),
        Sample(category: "Video", name: "preview-poster.jpg", width: 1920, height: 1080, hue: 0.02),
    ]

    /// A fresh folder with the samples for Vivi and Postboard (Postboard opens fast enough for snapshots);
    /// other seed apps have none, so their empty state shows.
    static func prepare() -> URL {
        let files = FileManager.default
        try? files.removeItem(at: folder)
        for (id, sample) in ["vivi", "postboard"].flatMap({ id in vivi.map { (id, $0) } }) {
            let target = MediaFolder.folder(root: folder, cardID: id).appending(path: sample.category)
            try? files.createDirectory(at: target, withIntermediateDirectories: true)
            write(sample, to: target.appending(path: sample.name))
        }
        return folder
    }

    private static func write(_ sample: Sample, to url: URL) {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: nil, width: sample.width, height: sample.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return }
        let top = NSColor(hue: sample.hue, saturation: 0.55, brightness: 0.95, alpha: 1).cgColor
        let bottom = NSColor(hue: sample.hue + 0.08, saturation: 0.75, brightness: 0.45, alpha: 1).cgColor
        if let gradient = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: [0, 1]) {
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: sample.height), options: [])
        }
        let side = CGFloat(min(sample.width, sample.height))
        context.setFillColor(NSColor.white.withAlphaComponent(0.85).cgColor)
        context.fillEllipse(in: CGRect(x: CGFloat(sample.width) / 2 - side * 0.18, y: CGFloat(sample.height) / 2 - side * 0.18, width: side * 0.36, height: side * 0.36))
        guard let image = context.makeImage() else { return }
        let type = url.pathExtension == "jpg" ? UTType.jpeg : UTType.png
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
    }
}
#endif
