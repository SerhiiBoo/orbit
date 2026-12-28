#if DEBUG
import Foundation
import OrbitCore

/// `-seed` works on a scratch copy of the bundled cards, so edits never write into the app bundle.
@MainActor
enum SeedFolder {
    static let scratchRoot = "/private/tmp/claude-501/"
    static let copy = URL(filePath: scratchRoot + "orbit-seed")
    /// Seed cards point their `repo:` here, so actions and repo reads never reach a real project.
    static let repos = URL(filePath: scratchRoot + "orbit-seed-repos")
    static let defaultsSuite = "app.orbit.mac.seed"

    /// The folder and defaults for a seed run. A fresh copy also resets the defaults,
    /// so the "updated" marks start from the same state every run.
    static func prepare(_ options: LaunchOptions) -> (folder: URL, defaults: UserDefaults, fresh: Bool)? {
        guard let defaults = UserDefaults(suiteName: defaultsSuite) else {
            print("Seed: no defaults suite")
            return nil
        }
        if let given = options.seedFolder {
            if let folder = scratchFolder(given) { return (folder, defaults, false) }
            print("Seed: ignoring -seedFolder \(given): not under \(scratchRoot)")
        }
        guard let bundled = Bundle.main.url(forResource: "SeedCards", withExtension: nil) else {
            print("Seed: no SeedCards in the bundle")
            return nil
        }
        let files = FileManager.default
        do {
            if files.fileExists(atPath: copy.path()) { try files.removeItem(at: copy) }
            try files.copyItem(at: bundled, to: copy)
            for id in options.seedSkip {
                try? files.removeItem(at: copy.appending(path: id + ".md"))
            }
            try makeRepoFolders(for: copy)
        } catch {
            print("Seed: could not copy the seed cards: \(error.localizedDescription)")
            return nil
        }
        defaults.removePersistentDomain(forName: defaultsSuite)
        SeedKeys.prepare(repo: repos.appending(path: "vivi"), defaults: defaults)
        SeedKeys.prepareDated(repos: repos, defaults: defaults)
        return (copy, defaults, true)
    }

    /// The given folder when it lies inside the scratch root, else nil.
    static func scratchFolder(_ path: String) -> URL? {
        let root = URL(filePath: scratchRoot).standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
        let folder = URL(filePath: path).standardizedFileURL.resolvingSymlinksInPath()
        let resolved = folder.path(percentEncoded: false)
        let prefix = root.hasSuffix("/") ? root : root + "/"
        return resolved.hasPrefix(prefix) && resolved.count > prefix.count ? folder : nil
    }

    /// As in the approved screens: these apps' repos have a commit newer than their card, so they read as outdated.
    static let outdated: Set<String> = ["attiko", "invoice-tracker"]
    /// Older than Vivi's card, so the commit doesn't move Attiko to the top of the order.
    static let outdatedCommitDate = "2026-12-05T12:00:00Z"

    /// A git repo with one empty commit for each seed card whose `repo:` is `repos/<id>`, so an action has
    /// a folder to run in and the "outdated" marks show. Other paths (Odd's `not-a-repo`) stay missing.
    private static func makeRepoFolders(for folder: URL) throws {
        try? FileManager.default.removeItem(at: repos)
        for url in RoundTrip.markdownFiles(in: folder) {
            let id = url.deletingPathExtension().lastPathComponent
            let repo = repos.appending(path: id)
            let card = CardParser.parse(RoundTrip.read(url), id: id)
            // A fresh copy is dated now; the card's own date keeps the order as in the approved screens.
            if let updated = card.updated {
                try FileManager.default.setAttributes([.modificationDate: updated], ofItemAtPath: url.path(percentEncoded: false))
            }
            guard card.repo == repo.path(percentEncoded: false) else { continue }
            try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
            let sameDay = card.updated.map { $0.formatted(.iso8601) } ?? outdatedCommitDate
            commit(in: repo, date: outdated.contains(id) ? outdatedCommitDate : sameDay)
            if let ahead = unshipped[id] { addDevelop(in: repo, commits: ahead, date: sameDay) }
            if id == "vivi" { try Data("draft\n".utf8).write(to: repo.appending(path: "notes.txt")) }
        }
    }

    /// Develop is this many commits ahead of main, so "to ship" shows.
    static let unshipped = ["vivi": 3, "postboard": 1]

    private static func addDevelop(in repo: URL, commits: Int, date: String) {
        let path = repo.path(percentEncoded: false)
        _ = RepoInfo.output(of: git, arguments: ["-C", path, "checkout", "-q", "-b", "develop"], timeout: 5)
        for _ in 0..<commits {
            _ = RepoInfo.output(
                of: git, arguments: ["-C", path] + settings + ["commit", "-q", "--allow-empty", "-m", "Seed work"],
                environment: dated(date), timeout: 5
            )
        }
    }

    private static let git = URL(filePath: "/usr/bin/git")
    private static let settings = ["-c", "user.name=Seed", "-c", "user.email=seed@example.com", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null"]

    private static func dated(_ date: String) -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_AUTHOR_DATE"] = date
        environment["GIT_COMMITTER_DATE"] = date
        return environment
    }

    /// Commits per month before each card's date, so Claude splits by work without moving the last commit.
    static let work: [String: [String: Int]] = [
        "mandry": ["2026-06": 10, "2026-07": 6, "2026-08": 2],
        "vivi": ["2026-06": 4, "2026-07": 6, "2026-08": 8],
        "wimmo": ["2026-07": 3, "2026-08": 4],
        "postboard": ["2026-08": 1],
    ]

    private static func commit(in repo: URL, date: String) {
        let environment = dated(date)
        let path = repo.path(percentEncoded: false)
        _ = RepoInfo.output(of: git, arguments: ["-C", path, "init", "-q", "-b", "main"], environment: environment, timeout: 5)
        for (month, count) in work[repo.lastPathComponent] ?? [:] {
            for _ in 0..<count {
                _ = RepoInfo.output(
                    of: git, arguments: ["-C", path] + settings + ["commit", "-q", "--allow-empty", "-m", "Seed work"],
                    environment: dated(month + "-10T12:00:00Z"), timeout: 5
                )
            }
        }
        _ = RepoInfo.output(
            of: git, arguments: ["-C", path] + settings + ["commit", "-q", "--allow-empty", "-m", "Seed"],
            environment: environment, timeout: 5
        )
        // A quiet command prints nothing, so check for the commit itself.
        if RepoInfo.output(of: git, arguments: ["-C", path, "rev-parse", "HEAD"], timeout: 5) == nil {
            print("Seed: no commit in \(path)")
        }
    }

    /// As in the approved screens: Vivi and Postboard changed since the last look, the rest didn't.
    /// Each was opened on its card's date, so opening doesn't reorder the seed apps.
    static func stage(_ store: CardStore) async {
        if !store.isLoaded { await store.load() }
        for card in store.cards where !["vivi", "postboard"].contains(card.id) {
            store.markOpened(card.id, at: card.updated ?? .distantPast)
        }
    }
}
#endif
