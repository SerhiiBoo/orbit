import Foundation
import ImageIO

/// One image in an app's media folder.
public struct MediaItem: Identifiable, Hashable, Sendable {
    public let url: URL
    /// The folder the file sits in, e.g. "Screenshots".
    public let category: String
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let bytes: Int64
    public let modified: Date

    public var id: URL { url }
    public var name: String { url.lastPathComponent }

    /// "1290 × 2796 · 1.2 MB".
    public var sizeText: String {
        let file = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        guard pixelWidth > 0, pixelHeight > 0 else { return file }
        return "\(pixelWidth) × \(pixelHeight) · \(file)"
    }
}

/// Images live in `<root>/<card id>/<category>/<file>`. Any folder name is a category, so agents
/// attach an image by copying it in; Orbit never keeps its own list.
public enum MediaFolder {
    public static let starterCategories = ["Screenshots", "Icons", "Promo", "Social", "Video"]
    /// Where dropped files go when no category is picked.
    public static let unsorted = "Unsorted"
    static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "gif", "webp", "tiff", "bmp"]

    public static func folder(root: URL, cardID: String) -> URL {
        root.appending(path: cardID, directoryHint: .isDirectory)
    }

    /// Every image of the card, newest first. Files at the card folder's top level go under "Unsorted".
    public static func scan(root: URL, cardID: String) -> [MediaItem] {
        let base = folder(root: root, cardID: cardID)
        let files = FileManager.default
        guard let entries = try? files.contentsOfDirectory(at: base, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else {
            return []
        }
        var items: [MediaItem] = []
        for entry in entries {
            if isDirectory(entry) {
                let inner = (try? files.contentsOfDirectory(at: entry, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
                items += inner.compactMap { item($0, category: entry.lastPathComponent) }
            } else if let top = item(entry, category: unsorted) {
                items.append(top)
            }
        }
        return items.sorted { $0.modified > $1.modified }
    }

    /// Category folders that exist for the card, even empty ones, sorted by name.
    public static func categories(root: URL, cardID: String) -> [String] {
        let base = folder(root: root, cardID: cardID)
        let entries = (try? FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
        return entries.filter(isDirectory).map(\.lastPathComponent).sorted()
    }

    /// Copies the files into the category folder; a taken name gets " 2", " 3"… Returns the new files.
    @discardableResult
    public static func add(_ sources: [URL], category: String, root: URL, cardID: String) throws -> [URL] {
        let name = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidCategory(name) else { throw MediaError.badCategory(category) }
        let target = folder(root: root, cardID: cardID).appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        var added: [URL] = []
        for source in sources.flatMap({ images(in: $0) }) {
            let destination = freeName(source.lastPathComponent, in: target)
            try FileManager.default.copyItem(at: source, to: destination)
            added.append(destination)
        }
        return added
    }

    /// Writes image data (a pasted or dragged image with no file) as a PNG or the given type.
    @discardableResult
    public static func add(data: Data, fileName: String, category: String, root: URL, cardID: String) throws -> URL {
        let name = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidCategory(name) else { throw MediaError.badCategory(category) }
        let target = folder(root: root, cardID: cardID).appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        let destination = freeName(fileName, in: target)
        try data.write(to: destination, options: .withoutOverwriting)
        return destination
    }

    /// A folder name: not empty, no slashes, no leading dot.
    public static func isValidCategory(_ name: String) -> Bool {
        !name.isEmpty && !name.contains("/") && !name.contains(":") && !name.hasPrefix(".")
    }

    public static func isImage(_ url: URL) -> Bool {
        imageExtensions.contains(url.pathExtension.lowercased())
    }

    /// The image itself, or every image inside a dropped folder and its subfolders, by name.
    static func images(in url: URL) -> [URL] {
        guard isDirectory(url) else { return isImage(url) ? [url] : [] }
        let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        let found = (walker?.allObjects as? [URL] ?? []).filter(isImage)
        return found.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    private static func item(_ url: URL, category: String) -> MediaItem? {
        guard isImage(url) else { return nil }
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let (width, height) = pixelSize(url)
        return MediaItem(
            url: url, category: category, pixelWidth: width, pixelHeight: height,
            bytes: Int64(values?.fileSize ?? 0), modified: values?.contentModificationDate ?? .distantPast
        )
    }

    /// Reads the size from the file header without decoding the image.
    static func pixelSize(_ url: URL) -> (Int, Int) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return (0, 0) }
        let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        return (width, height)
    }

    private static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }

    private static func freeName(_ fileName: String, in folder: URL) -> URL {
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        var candidate = folder.appending(path: fileName)
        var number = 2
        while FileManager.default.fileExists(atPath: candidate.path(percentEncoded: false)) {
            candidate = folder.appending(path: ext.isEmpty ? "\(base) \(number)" : "\(base) \(number).\(ext)")
            number += 1
        }
        return candidate
    }
}

public enum MediaError: LocalizedError {
    case badCategory(String)

    public var errorDescription: String? {
        switch self {
        case .badCategory(let name): "“\(name)” can't be a category name."
        }
    }
}
