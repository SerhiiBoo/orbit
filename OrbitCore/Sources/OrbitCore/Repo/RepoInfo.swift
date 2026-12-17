import Foundation

/// What Orbit reads from an app's repo. Any failure leaves a field nil; the UI shows "–".
public struct RepoInfo: Sendable, Equatable {
    public var lastCommit: Date?
    public var version: String?
    public var build: String?
    /// `main` or `master`, when the repo also has `develop`.
    public var releaseBranch: String?
    /// Commits on develop that the release branch doesn't have yet.
    public var unshipped: Int?
    /// Changed or new files not committed (ignored files don't count).
    public var uncommitted: Int?
    /// Commits on any branch not on any remote; nil when the repo has no remote.
    public var unpushed: Int?
    /// Commits per month on any local branch, merges left out; nil when git could not be read.
    public var commits: [Month: Int]?

    public init(
        lastCommit: Date? = nil, version: String? = nil, build: String? = nil,
        releaseBranch: String? = nil, unshipped: Int? = nil, uncommitted: Int? = nil, unpushed: Int? = nil,
        commits: [Month: Int]? = nil
    ) {
        self.lastCommit = lastCommit
        self.version = version
        self.build = build
        self.releaseBranch = releaseBranch
        self.unshipped = unshipped
        self.uncommitted = uncommitted
        self.unpushed = unpushed
        self.commits = commits
    }

    @concurrent
    public static func read(repo: String) async -> RepoInfo {
        let folder = URL(filePath: (repo as NSString).expandingTildeInPath)
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path(percentEncoded: false), isDirectory: &isFolder),
              isFolder.boolValue else { return RepoInfo() }
        let projectYML = try? String(contentsOf: folder.appending(path: "project.yml"), encoding: .utf8)
        let release = releaseBranch(folder)
        return RepoInfo(
            lastCommit: git(folder, ["log", "-1", "--format=%ct"]).flatMap(TimeInterval.init).map(Date.init(timeIntervalSince1970:)),
            version: projectYML.flatMap { setting("MARKETING_VERSION", in: $0) },
            build: projectYML.flatMap { setting("CURRENT_PROJECT_VERSION", in: $0) },
            releaseBranch: release,
            unshipped: release.flatMap { git(folder, ["rev-list", "--count", "refs/heads/\($0)..refs/heads/develop"]) }.flatMap { Int($0) },
            uncommitted: git(folder, ["status", "--porcelain"]).map { $0.isEmpty ? 0 : $0.components(separatedBy: "\n").count },
            unpushed: hasRemote(folder) ? git(folder, ["rev-list", "--count", "--branches", "--not", "--remotes"]).flatMap { Int($0) } : nil,
            commits: commitsByMonth(folder)
        )
    }

    static let gitTimeout: TimeInterval = 3

    /// Read-only git: no index lock that could get in the way of a running session, never a prompt,
    /// never a fetch. Nil when the command fails.
    private static func git(_ folder: URL, _ arguments: [String]) -> String? {
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_OPTIONAL_LOCKS"] = "0"
        environment["GIT_TERMINAL_PROMPT"] = "0"
        return output(
            of: URL(filePath: "/usr/bin/git"),
            arguments: ["-C", folder.path(percentEncoded: false)] + arguments,
            environment: environment, timeout: gitTimeout
        )
    }

    /// Repos without a develop branch ship from where they work, so there is nothing to count.
    private static func releaseBranch(_ folder: URL) -> String? {
        guard git(folder, ["rev-parse", "--verify", "--quiet", "refs/heads/develop"]) != nil else { return nil }
        return ["main", "master"].first { git(folder, ["rev-parse", "--verify", "--quiet", "refs/heads/\($0)"]) != nil }
    }

    /// One line per month (`  42\t2026-11`), so the output stays short however many commits there are.
    private static func commitsByMonth(_ folder: URL) -> [Month: Int]? {
        guard let text = git(folder, [
            "shortlog", "-s", "--group=format:%ad", "--date=format-local:%Y-%m", "--branches", "--no-merges",
        ]) else { return nil }
        var result: [Month: Int] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "\t")
            guard parts.count == 2, let count = Int(parts[0].trimmingCharacters(in: .whitespaces)),
                  let month = Month(text: String(parts[1])) else { continue }
            result[month, default: 0] += count
        }
        return result
    }

    private static func hasRemote(_ folder: URL) -> Bool {
        guard let remotes = git(folder, ["remote"]) else { return false }
        return !remotes.isEmpty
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
