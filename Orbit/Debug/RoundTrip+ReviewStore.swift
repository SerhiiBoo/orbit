#if DEBUG
import Foundation
import OrbitCore

/// Store, iCloud, cost, repo and price review checks for `-roundtrip`.
@MainActor
extension RoundTrip {
    static let edgeFolder = URL(filePath: "/private/tmp/claude-501/orbit-edge")
    static let ymlFolder = URL(filePath: "/private/tmp/claude-501/orbit-yml")

    /// Pumps the run loop until the store's first read is done (the read runs off the main actor).
    static func waitLoaded(_ store: CardStore) {
        let start = Date()
        while !store.isLoaded, Date().timeIntervalSince(start) < 10 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    // MARK: 2 and 3 in the store, 4 iCloud

    static func checkReviewStore(seed: URL, _ checks: Checks) {
        let fileManager = FileManager.default
        do {
            if fileManager.fileExists(atPath: edgeFolder.path()) { try fileManager.removeItem(at: edgeFolder) }
            try fileManager.createDirectory(at: edgeFolder, withIntermediateDirectories: true)
            try fileManager.copyItem(at: seed.appending(path: "edge/edge.md"), to: edgeFolder.appending(path: "edge.md"))
            try fileManager.copyItem(at: seed.appending(path: "shared.md"), to: edgeFolder.appending(path: "shared.md"))
        } catch {
            checks.check(2, false, "could not set up \(edgeFolder.path()): \(error.localizedDescription)")
            return
        }
        guard let defaults = UserDefaults(suiteName: defaultsSuite) else { return }
        defaults.removePersistentDomain(forName: defaultsSuite)
        let store = CardStore(folder: edgeFolder, defaults: defaults)
        waitLoaded(store)
        checks.check(4, store.isLoaded && store.card("edge") != nil && store.loading.isEmpty,
                     "cards outside iCloud (no downloading status) load off the main actor")
        checks.check(4, !CardStore.needsDownload(nil) && !CardStore.needsDownload(.current)
                     && CardStore.needsDownload(.notDownloaded) && CardStore.needsDownload(.downloaded),
                     "only a current iCloud file or a non-iCloud file is read; others are downloaded first (real iCloud not tested)")

        let url = store.fileURL("edge")
        store.markOpened("edge")
        let before = read(url)
        checks.check(2, throwsError(.notFound) { try store.edit("edge", .dropStep(title: "No such step")) } && read(url) == before,
                     "an edit that changes nothing is not written and throws notFound")
        checks.check(3, throwsError(.duplicateTitle) { try store.edit("edge", .addStep(title: "Same title", owner: .you)) }
                     && throwsError(.duplicateTitle) { try store.edit("edge", .mergeStep(newTitle: "Same title", into: "Indented note step")) }
                     && read(url) == before,
                     "the store throws duplicateTitle for addStep and mergeStep with an open step's title")

        appendOutsideLog(url)
        try? store.edit("edge", .addStep(title: "Step after an outside change", owner: .agents))
        checks.check(2, store.isUpdated("edge") && read(url).contains("Step after an outside change"),
                     "an outside change Serhii hasn't seen still shows updated after his own edit")
        store.markOpened("edge")
        try? store.edit("edge", .setStepOwner(title: "Step after an outside change", .you))
        checks.check(2, !store.isUpdated("edge"), "after opening, his own edit doesn't show updated")
    }

    private static func throwsError(_ expected: CardStoreError, _ body: () throws -> Void) -> Bool {
        do {
            try body()
            return false
        } catch {
            return (error as? CardStoreError) == expected
        }
    }

    private static func appendOutsideLog(_ url: URL) {
        let changed = read(url).replacingOccurrences(of: "\n## Links", with: "\n## Log\n- 2026-12-11 Outside line\n\n## Links")
        try? changed.write(to: url, atomically: false, encoding: .utf8)
    }

    // MARK: 7 Costs, 14 prices

    static func checkReviewCosts(seed: URL, _ checks: Checks) {
        let edge = CardParser.parse(read(seed.appending(path: "edge/edge.md")), id: "edge")
        let shared = CardParser.parse(read(seed.appending(path: "shared.md")), id: "shared")
        let others = markdownFiles(in: seed)
            .filter { $0.lastPathComponent != "shared.md" }
            .map { CardParser.parse(read($0), id: $0.deletingPathExtension().lastPathComponent) }
            .filter { !$0.name.isEmpty }
        let all = others + [edge]
        let cost = Costs.app(edge, shared: shared, all: all)
        let names = cost.shares.map(\.name)
        let figma = cost.shares.first { $0.name == "figma" }
        let total = Costs.total(all: all, shared: shared)
        checks.check(7, names == ["Apple Developer Program", "figma"] && figma?.perMonth == nil && figma?.price == .unknown
                     && cost.missing == 2 && total.shared.contains { $0.name == "figma" },
                     "shared id missing from shared.md shows as 'figma' with no price; apple-developer listed twice counts once")

        let yearly = Price.yearly(100).perMonth ?? 0
        let threeExact = Costs.displayPerMonth(yearly * 3)
        let oneShown = Costs.displayPerMonth(yearly)
        checks.check(14, threeExact == "$25" && oneShown == "$8.33" && Costs.displayPerMonth(Decimal(string: "2.5")!) == "$2.50",
                     "yearly price kept exact (3 × $100/yr = \(threeExact)), shown rounded to cents (\(oneShown))")
    }

    // MARK: 11 git timeout, 12 project.yml comments

    static func checkReviewRepo(_ checks: Checks) {
        let start = Date()
        let output = RepoInfo.output(of: URL(filePath: "/bin/sleep"), arguments: ["10"], timeout: 3)
        let seconds = Date().timeIntervalSince(start)
        checks.check(11, output == nil && seconds < 4, "a command still running after 3 s is ended (\(String(format: "%.2f", seconds)) s)")

        let yml = "settings:\n  MARKETING_VERSION: 1.2.0 # bump on release\n  CURRENT_PROJECT_VERSION: \"7\" # build\n"
        do {
            try FileManager.default.createDirectory(at: ymlFolder, withIntermediateDirectories: true)
            try yml.write(to: ymlFolder.appending(path: "project.yml"), atomically: true, encoding: .utf8)
        } catch {
            checks.check(12, false, "could not write \(ymlFolder.path()): \(error.localizedDescription)")
            return
        }
        let box = ReviewBox()
        let repoStart = Date()
        Task { box.info = await RepoInfo.read(repo: ymlFolder.path()) }
        while box.info == nil, Date().timeIntervalSince(repoStart) < 10 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        checks.check(12, box.info?.version == "1.2.0" && box.info?.build == "7",
                     "project.yml values cut at ' #' (version \(box.info?.version ?? "nil"), build \(box.info?.build ?? "nil"))")
    }
}

@MainActor
private final class ReviewBox {
    var info: RepoInfo?
}
#endif
