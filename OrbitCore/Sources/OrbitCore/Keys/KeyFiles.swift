import Foundation

/// `.env` and `.xcconfig` lines in an app's repo, and the private temp files that carry values to the
/// supabase CLI. A repo file is written only when git ignores it, by an atomic replace that keeps
/// every other line.
enum KeyFiles {
    enum Format {
        case env
        case xcconfig
    }

    struct Failure: Error {
        let reason: String
    }

    // MARK: Encoding

    /// `"…"` with the escapes the supabase CLI's .env reader undoes (`\\`, `\"`, `\n`, `\$`).
    static func envQuoted(_ value: String) -> String {
        var out = "\""
        for character in value {
            switch character {
            case "\\": out += "\\\\"
            case "\"": out += "\\\""
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "$": out += "\\$"
            default: out.append(character)
            }
        }
        return out + "\""
    }

    static func envUnquoted(_ raw: String) -> String {
        let text = raw.trimmingCharacters(in: .whitespaces)
        if text.count >= 2, text.hasPrefix("'"), text.hasSuffix("'") { return String(text.dropFirst().dropLast()) }
        guard text.count >= 2, text.hasPrefix("\""), text.hasSuffix("\"") else {
            return text.range(of: " #").map { String(text[..<$0.lowerBound]) } ?? text
        }
        var out = ""
        var escaped = false
        for character in text.dropFirst().dropLast() {
            if escaped {
                switch character {
                case "n": out.append("\n")
                case "r": out.append("\r")
                default: out.append(character)
                }
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else {
                out.append(character)
            }
        }
        return out
    }

    /// Private temp files that carry values start with this, so a launch can remove what a crash left.
    static let tempPrefix = "orbit-keys-"

    /// xcconfig reads `//` as a comment; `$()` between the slashes is the usual way to write it.
    static func xcconfigValue(_ value: String) -> String {
        var out = ""
        var previous: Character?
        for character in value {
            if character == "/", previous == "/" { out += "$()" }
            out.append(character)
            previous = character
        }
        return out
    }

    static func line(_ key: String, _ value: String, format: Format) -> String {
        switch format {
        case .env: "\(key)=\(envQuoted(value))"
        case .xcconfig: "\(key) = \(xcconfigValue(value))"
        }
    }

    /// The key a line sets, if any: `KEY=…`, `export KEY=…`, `KEY = …`.
    static func key(of line: String) -> String? {
        var text = line.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("export ") { text = String(text.dropFirst(7)).trimmingCharacters(in: .whitespaces) }
        guard let equals = text.firstIndex(of: "=") else { return nil }
        let key = text[..<equals].trimmingCharacters(in: .whitespaces)
        return key.isEmpty || key.hasPrefix("#") || key.hasPrefix("//") ? nil : key
    }

    static func value(of line: String, format: Format) -> String? {
        guard let equals = line.firstIndex(of: "=") else { return nil }
        let raw = String(line[line.index(after: equals)...])
        switch format {
        case .env: return envUnquoted(raw)
        case .xcconfig: return raw.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "$()", with: "")
        }
    }

    // MARK: Repo files

    /// The file inside the repo. Refused when any part of the path is a link, so the file git checks
    /// for being ignored is the file that gets written.
    static func resolve(_ path: String, repo: String) throws(Failure) -> URL {
        let root = URL(filePath: (repo as NSString).expandingTildeInPath).resolvingSymlinksInPath().standardizedFileURL
        var current = root
        for part in path.split(separator: "/") {
            guard part != "..", part != "." else { throw Failure(reason: "\(path) is outside the repo") }
            current = current.appending(path: String(part))
            var info = stat()
            if lstat(current.path(percentEncoded: false), &info) == 0, info.st_mode & S_IFMT == S_IFLNK {
                throw Failure(reason: "\(path) goes through a link")
            }
        }
        return current
    }

    /// True when git ignores the path, so a secret written there can't be committed.
    static func isIgnored(_ path: String, repo: String) -> Bool {
        let folder = (repo as NSString).expandingTildeInPath
        let output = KeyProcess.run(URL(filePath: "/usr/bin/git"), ["-C", folder, "check-ignore", "-q", "--", path], timeout: 5)
        return output?.status == 0
    }

    /// Current values of the given keys in the file (missing file = none).
    static func read(_ url: URL, format: Format) -> [String: String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        var found: [String: String] = [:]
        for line in text.components(separatedBy: .newlines) {
            guard let key = key(of: line), found[key] == nil, let value = value(of: line, format: format) else { continue }
            found[key] = value
        }
        return found
    }

    /// Sets the keys, keeping every other line as it was. Writes a private temp file in the same
    /// folder, then renames it over the old one.
    static func write(_ values: [(key: String, value: String)], to url: URL, format: Format) throws(Failure) {
        if format == .xcconfig, values.contains(where: { $0.value.contains("\n") || $0.value.contains("$") }) {
            throw Failure(reason: "an xcconfig value can't hold several lines or a $")
        }
        let files = FileManager.default
        let path = url.path(percentEncoded: false)
        let old = files.fileExists(atPath: path) ? (try? String(contentsOf: url, encoding: .utf8)) : ""
        guard let old else { throw Failure(reason: "can't read \(url.lastPathComponent)") }
        var lines = old.isEmpty ? [] : old.components(separatedBy: "\n")
        if lines.last == "" { lines.removeLast() }
        for (key, value) in values {
            let newLine = line(key, value, format: format)
            if let index = lines.firstIndex(where: { self.key(of: $0) == key }) {
                lines[index] = newLine
                // Later lines for the same key would win when the file is read; drop them.
                lines = lines.enumerated().filter { $0.offset <= index || self.key(of: $0.element) != key }.map(\.element)
            } else {
                lines.append(newLine)
            }
        }
        let text = lines.joined(separator: "\n") + "\n"
        let mode = (try? files.attributesOfItem(atPath: path)[.posixPermissions] as? NSNumber)?.uint16Value ?? 0o600
        try files.createDirectory(at: url.deletingLastPathComponent())
        // The temp file sits in the private temp folder (same volume), never in the repo, where a
        // crash before the rename would leave a secret git doesn't ignore.
        let temp = files.temporaryDirectory.appending(path: tempPrefix + UUID().uuidString)
        do throws(Failure) {
            try writePrivate(Data(text.utf8), to: temp)
            chmod(temp.path(percentEncoded: false), mode_t(mode))
            guard rename(temp.path(percentEncoded: false), path) == 0 else { throw Failure(reason: "can't replace \(url.lastPathComponent)") }
        } catch {
            unlink(temp.path(percentEncoded: false))
            throw error
        }
    }

    /// A new file only this user can read, made with 0600 from the start.
    static func writePrivate(_ data: Data, to url: URL) throws(Failure) {
        let descriptor = open(url.path(percentEncoded: false), O_WRONLY | O_CREAT | O_EXCL, 0o600)
        guard descriptor >= 0 else { throw Failure(reason: "can't make a private file") }
        defer { close(descriptor) }
        let written = data.withUnsafeBytes { buffer in Darwin.write(descriptor, buffer.baseAddress, buffer.count) }
        guard written == data.count, fsync(descriptor) == 0 else { throw Failure(reason: "can't write a private file") }
    }
}

private extension FileManager {
    func createDirectory(at url: URL) throws(KeyFiles.Failure) {
        do {
            try createDirectory(at: url, withIntermediateDirectories: true)
        } catch {
            throw KeyFiles.Failure(reason: "can't make \(url.lastPathComponent)/")
        }
    }
}
