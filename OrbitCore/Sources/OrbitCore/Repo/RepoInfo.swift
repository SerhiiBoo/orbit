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

    static let gitTimeout: TimeInterval = 3

    private static func lastCommit(_ folder: URL) -> Date? {
        // Read-only: no index lock that could get in the way of a running session, never a prompt.
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_OPTIONAL_LOCKS"] = "0"
        environment["GIT_TERMINAL_PROMPT"] = "0"
        guard let text = output(
            of: URL(filePath: "/usr/bin/git"),
            arguments: ["-C", folder.path(percentEncoded: false), "log", "-1", "--format=%ct"],
            environment: environment, timeout: gitTimeout
        ), let seconds = TimeInterval(text) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    /// Runs a command with stdin closed and returns its trimmed output, or nil when it fails
    /// or is still running after `timeout` seconds (it is then terminated).
    public static func output(
        of executable: URL, arguments: [String], environment: [String: String]? = nil, timeout: TimeInterval
    ) -> String? {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        if let environment { process.environment = environment }
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        do {
            try process.run()
        } catch {
            return nil
        }
        // Wait for the exit, not for the pipe: a hung child may keep the pipe open.
        if exited.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            return nil
        }
        // Short outputs only: a child that fills the pipe buffer blocks and hits the timeout.
        guard process.terminationStatus == 0, let data = try? pipe.fileHandleForReading.readToEnd() else { return nil }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// First `KEY: value` line with a real value; targets that point at `$(KEY)` are skipped.
    static func setting(_ key: String, in projectYML: String) -> String? {
        for line in projectYML.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(key + ":") else { continue }
            var raw = trimmed.dropFirst(key.count + 1)
            // A YAML comment after the value: `MARKETING_VERSION: 1.2.0 # bump on release`.
            if let comment = raw.range(of: " #") { raw = raw[..<comment.lowerBound] }
            let value = raw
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
