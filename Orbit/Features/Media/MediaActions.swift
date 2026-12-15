import AppKit
import OrbitCore
import SwiftUI
import UniformTypeIdentifiers

/// What can be done to an image: copy, show, trash, and bringing new images in.
@MainActor
enum MediaActions {
    /// Puts the image on the clipboard as one item holding both the file and its picture data, so Finder
    /// and chat apps can each paste it. Two separate items made apps that accept both paste it twice.
    static func copy(_ item: MediaItem, to board: NSPasteboard = .general) {
        copy([item], to: board)
    }

    /// One clipboard item per image, so pasting several gives each image once.
    static func copy(_ items: [MediaItem], to board: NSPasteboard = .general) {
        board.clearContents()
        board.writeObjects(items.map(entry))
    }

    private static func entry(_ item: MediaItem) -> NSPasteboardItem {
        let entry = NSPasteboardItem()
        entry.setString(item.url.absoluteString, forType: .fileURL)
        if let data = try? Data(contentsOf: item.url) {
            let type = UTType(filenameExtension: item.url.pathExtension) ?? .png
            entry.setData(data, forType: NSPasteboard.PasteboardType(type.identifier))
            // Apps that only read TIFF or PNG still get the picture.
            if type != .png, let png = NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:]) {
                entry.setData(png, forType: .png)
            }
        }
        return entry
    }

    static func reveal(_ item: MediaItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    /// Undo copies live here; iCloud Drive's Trash can't be read back by Orbit.
    static let undoFolder = FileManager.default.temporaryDirectory.appending(path: "media-undo", directoryHint: .isDirectory)

    /// Moves the file to the Trash the way Finder does. `FileManager.trashItem` is refused for files in
    /// iCloud Drive (the vault), whose Trash Orbit may not touch. Returns a copy kept for Undo.
    static func trash(_ item: MediaItem) async throws -> URL {
        let files = FileManager.default
        try files.createDirectory(at: undoFolder, withIntermediateDirectories: true)
        let copy = undoFolder.appending(path: UUID().uuidString + "-" + item.name)
        try files.copyItem(at: item.url, to: copy)
        do {
            try await NSWorkspace.shared.recycle([item.url])
        } catch {
            try? files.removeItem(at: copy)
            throw error
        }
        return copy
    }

    /// Writes the kept copy back to where the image was.
    static func putBack(_ copy: URL, to original: URL) throws {
        try FileManager.default.moveItem(at: copy, to: original)
    }

    /// Asks for images in an open panel and copies them into the category.
    static func choose(into category: String, root: URL, cardID: String) throws -> Int {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.allowedContentTypes = [.image, .folder]
        panel.message = "Pick images or folders. ⌘-click or Shift-click to pick several."
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return 0 }
        return try MediaFolder.add(panel.urls, category: category, root: root, cardID: cardID).count
    }

    /// Copies dropped files, or writes a dropped image that has no file, into the category.
    static func drop(_ providers: [NSItemProvider], into category: String, root: URL, cardID: String, done: @escaping @MainActor (Result<Int, Error>) -> Void) {
        Task { @MainActor in
            var added = 0
            do {
                for provider in providers {
                    if let url = await fileURL(provider) {
                        added += try MediaFolder.add([url], category: category, root: root, cardID: cardID).count
                    } else if let data = await pngData(provider) {
                        let name = "Image \(Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).timeSeparator(.omitted))).png"
                        try MediaFolder.add(data: data, fileName: name, category: category, root: root, cardID: cardID)
                        added += 1
                    }
                }
                done(.success(added))
            } catch {
                done(.failure(error))
            }
        }
    }

    private static func fileURL(_ provider: NSItemProvider) async -> URL? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }

    private static func pngData(_ provider: NSItemProvider) async -> Data? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return nil }
        let data: Data? = await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
        guard let data, let image = NSImage(data: data), let tiff = image.tiffRepresentation else { return nil }
        return NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
    }
}
