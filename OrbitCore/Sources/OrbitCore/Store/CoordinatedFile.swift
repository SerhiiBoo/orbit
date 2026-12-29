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
    static func update(_ url: URL, createMissing: Bool = false, _ change: (String) throws -> String) throws -> Change {
        if createMissing {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        }
        var coordinationError: NSError?
        var result: Result<Change, Error> = .failure(CocoaError(.fileWriteUnknown))
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result {
                let missing = createMissing && !FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
                let text = missing ? "" : try String(contentsOf: url, encoding: .utf8)
                let changed = try change(text)
                if changed != text { try changed.write(to: url, atomically: true, encoding: .utf8) }
                return Change(before: text, after: changed)
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    /// Nil only when there is no such file; a file or folder that can't be read throws.
    private static func textIfPresent(_ url: URL) throws -> String? {
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    enum Failure: Error {
        /// The second file couldn't be written, and the first couldn't be put back.
        case firstNotRestored
    }

    /// Changes two files as one: both are read and both new texts are ready before either is written.
    /// `first` is written first, and put back as it was when `second` can't be written.
    /// A missing `first` reads as nil and stays missing.
    static func updateBoth(
        _ first: URL, _ second: URL, _ change: (_ first: String?, _ second: String) throws -> (String?, String)
    ) throws -> (first: Change?, second: Change) {
        var coordinationError: NSError?
        var result: Result<(first: Change?, second: Change), Error> = .failure(CocoaError(.fileWriteUnknown))
        NSFileCoordinator(filePresenter: nil).coordinate(
            writingItemAt: first, options: [], writingItemAt: second, options: [], error: &coordinationError
        ) { first, second in
            result = Result {
                let oldFirst = try textIfPresent(first)
                let oldSecond = try String(contentsOf: second, encoding: .utf8)
                let (newFirst, newSecond) = try change(oldFirst, oldSecond)
                let firstChange = oldFirst.map { Change(before: $0, after: newFirst ?? $0) }
                if let firstChange, firstChange.after != firstChange.before {
                    try firstChange.after.write(to: first, atomically: true, encoding: .utf8)
                }
                do {
                    if newSecond != oldSecond { try newSecond.write(to: second, atomically: true, encoding: .utf8) }
                } catch {
                    if let firstChange, firstChange.after != firstChange.before {
                        do {
                            try firstChange.before.write(to: first, atomically: true, encoding: .utf8)
                        } catch {
                            throw Failure.firstNotRestored
                        }
                    }
                    throw error
                }
                return (firstChange, Change(before: oldSecond, after: newSecond))
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }
}
