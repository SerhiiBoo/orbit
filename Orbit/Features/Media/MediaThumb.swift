import AppKit
import ImageIO
import OrbitCore
import SwiftUI

/// Downsampled images, read off the main thread and kept while the app runs.
@MainActor
enum MediaThumbnails {
    private static let cache = NSCache<NSString, NSImage>()

    static func cached(_ item: MediaItem, maxPixel: Int) -> NSImage? {
        cache.object(forKey: key(item, maxPixel))
    }

    static func load(_ item: MediaItem, maxPixel: Int) async -> NSImage? {
        if let hit = cached(item, maxPixel: maxPixel) { return hit }
        let url = item.url
        let decoded = await Task.detached(priority: .userInitiated) { downsample(url, maxPixel: maxPixel) }.value
        guard let decoded else { return nil }
        let image = NSImage(cgImage: decoded, size: NSSize(width: decoded.width, height: decoded.height))
        cache.setObject(image, forKey: key(item, maxPixel))
        return image
    }

    private static func key(_ item: MediaItem, _ maxPixel: Int) -> NSString {
        "\(item.url.path(percentEncoded: false))|\(item.modified.timeIntervalSince1970)|\(maxPixel)" as NSString
    }

    nonisolated private static func downsample(_ url: URL, maxPixel: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// One image fitted into its frame; a soft tile shows until it is read.
struct MediaThumb: View {
    let item: MediaItem
    var maxPixel = 480
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            if let shown = image ?? MediaThumbnails.cached(item, maxPixel: maxPixel) {
                Image(nsImage: shown).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "photo").font(Theme.plain(16)).foregroundStyle(Theme.faint)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: item) { image = await MediaThumbnails.load(item, maxPixel: maxPixel) }
    }
}
