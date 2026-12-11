import Foundation

/// What Orbit reads from an app's repo. Any failure leaves a field nil; the UI shows "–".
public struct RepoInfo: Sendable, Equatable {
    public var lastCommit: Date?
    public var version: String?
    public var build: String?

    public init(lastCommit: Date? = nil, version: String? = nil, build: String? = nil) {
        self.lastCommit = lastCommit
        self.version = version
        self.build = build
    }

    @concurrent
    public static func read(repo: String) async -> RepoInfo {
        let folder = URL(filePath: (repo as NSString).expandingTildeInPath)
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path(percentEncoded: false), isDirectory: &isFolder),
              isFolder.boolValue else { return RepoInfo() }
        let projectYML = try? String(contentsOf: folder.appending(path: "project.yml"), encoding: .utf8)
        return RepoInfo(
            lastCommit: lastCommit(folder),
            version: projectYML.flatMap { setting("MARKETING_VERSION", in: $0) },
            build: projectYML.flatMap { setting("CURRENT_PROJECT_VERSION", in: $0) }
        )
    }

    private static func lastCommit(_ folder: URL) -> Date? {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/git")
        process.arguments = ["-C", folder.path(percentEncoded: false), "log", "-1", "--format=%ct"]
        // Read-only: no index lock that could get in the way of a running session, never a prompt.
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_OPTIONAL_LOCKS"] = "0"
        environment["GIT_TERMINAL_PROMPT"] = "0"
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let output = Pipe()
        process.standardOutput = output
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let seconds = TimeInterval(text) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    /// First `KEY: value` line with a real value; targets that point at `$(KEY)` are skipped.
    static func setting(_ key: String, in projectYML: String) -> String? {
        for line in projectYML.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(key + ":") else { continue }
            let value = trimmed.dropFirst(key.count + 1)
                .trimmingCharacters(in: .whitespaces)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            if !value.isEmpty, !value.hasPrefix("$") { return value }
        }
        return nil
    }
}

/// The repo's last commit is 2 or more days newer than the card's `updated` date.
public func isOutdated(card: Card, repo: RepoInfo) -> Bool {
    guard let updated = card.updated, let commit = repo.lastCommit else { return false }
    return commit.timeIntervalSince(updated) >= 2 * 24 * 60 * 60
}
