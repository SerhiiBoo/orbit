import Foundation

/// Reads and writes through `NSFileCoordinator`, since the cards live in iCloud Drive.
enum CoordinatedFile {
    static func read(_ url: URL) throws -> String {
        var coordinationError: NSError?
        var result: Result<String, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result { try String(contentsOf: url, encoding: .utf8) }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    struct Change: Sendable {
        let before: String
        let after: String
    }

    /// Reads the file, changes the text and writes it back inside one coordinated write,
    /// so nobody else's write can land between the read and the write. Unchanged text is not written.
    /// With `createMissing`, a missing file reads as empty and is created with its folder.
    static func update(_ url: URL, createMissing: Bool = false, _ change: (String) -> String) throws -> Change {
        if createMissing {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        }
        var coordinationError: NSError?
        var result: Result<Change, Error> = .failure(CocoaError(.fileWriteUnknown))
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result {
                let missing = createMissing && !FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
                let text = missing ? "" : try String(contentsOf: url, encoding: .utf8)
                let changed = change(text)
                if changed != text { try changed.write(to: url, atomically: true, encoding: .utf8) }
                return Change(before: text, after: changed)
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }
}
