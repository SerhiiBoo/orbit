#if DEBUG
import Foundation
import OrbitCore

/// Checks for the review before 0.1.0. Prints `OK <n> …` or `FAIL <n> …`.
@MainActor
extension RoundTrip {
    static let fixesFolder = URL(filePath: "/private/tmp/claude-501/orbit-fixes")

    static func checkFixes(seed: URL) -> Bool {
        print("== Review fixes before 0.1.0")
        let checks = Checks()
        let edge = read(seed.appending(path: "edge/edge.md"))
        checkNoteBlocks(checks)
        checkCapEdits(edge, checks)
        checkApprovalKeys(checks)
        checkLinks(checks)
        checkSeedFolderArgument(checks)
        checkSeedRepos(seed: seed, checks)
        checkUnchanged(seed: seed, checks)
        return checks.ok
    }

    // MARK: 15 Notes keep their own sub-lines

    private static func checkNoteBlocks(_ checks: Checks) {
        let text = "# A\n\n## Notes\n- a\n  a1\n- b\n"
        let dropA = CardWriter.apply(.setNotes(["b"]), to: text)
        let dropB = CardWriter.apply(.setNotes(["a"]), to: text)
        let editA = CardWriter.apply(.setNotes(["a changed", "b"]), to: text)
        let added = CardWriter.apply(.setNotes(["new", "a", "b"]), to: text)
        checks.check(15, dropA == "# A\n\n## Notes\n- b\n", "setNotes: deleting '- a' removes its line 'a1' too, '- b' stays")
        checks.check(15, dropB == "# A\n\n## Notes\n- a\n  a1\n", "setNotes: deleting '- b' keeps 'a1' under '- a'")
        checks.check(15, editA == "# A\n\n## Notes\n- a changed\n  a1\n- b\n", "setNotes: an edited bullet keeps its own sub-line")
        checks.check(15, added == "# A\n\n## Notes\n- new\n- a\n  a1\n- b\n", "setNotes: a new first note goes above '- a', 'a1' stays with '- a'")
    }

    // MARK: 16 Cap drop + add or reopen in one edit

    private static func checkCapEdits(_ text: String, _ checks: Checks) {
        let refused = CardWriter.apply(.replaceStep(drop: "Indented note step", add: "Same title", owner: .you), to: text)
        checks.check(16, refused == text, "replaceStep with a title an open step has changes nothing: the dropped step stays")
        let replaced = CardParser.parse(
            CardWriter.apply(.replaceStep(drop: "Indented note step", add: "Brand new step", owner: .agents), to: text), id: "edge"
        )
        checks.check(16, !replaced.openSteps.contains { $0.title == "Indented note step" }
                     && replaced.openSteps.last?.title == "Brand new step" && replaced.openSteps.last?.owner == .agents,
                     "replaceStep drops one open step and adds the new one in one write")
        let reopened = CardParser.parse(CardWriter.apply(.reopenStep(drop: "Indented note step", reopen: "Done pinned"), to: text), id: "edge")
        checks.check(16, !reopened.openSteps.contains { $0.title == "Indented note step" }
                     && reopened.openSteps.last?.title == "Done pinned" && !reopened.doneSteps.contains { $0.title == "Done pinned" },
                     "reopenStep drops one open step and reopens the done one in one write")
        let missing = CardWriter.apply(.reopenStep(drop: "Indented note step", reopen: "No such step"), to: text)
        checks.check(16, missing == text, "reopenStep with no such done step changes nothing")
    }

    // MARK: 17 Approval keys and folders

    private static func checkApprovalKeys(_ checks: Checks) {
        let left = ActionApproval.key(cardID: "a", actionID: "b.c")
        let right = ActionApproval.key(cardID: "a.b", actionID: "c")
        checks.check(17, left != right, "approval keys differ for a + b.c and a.b + c (\(left) vs \(right))")
        let suite = "app.orbit.mac.fixes"
        guard let defaults = UserDefaults(suiteName: suite) else {
            checks.check(17, false, "no defaults suite")
            return
        }
        defaults.removePersistentDomain(forName: suite)
        let action = CardAction(id: "go", title: "Go", run: "echo go")
        ActionApproval.approve(cardID: "x", action: action, repo: "/private/tmp/claude-501/one", defaults: defaults)
        let same = ActionApproval.isApproved(cardID: "x", action: action, repo: "/private/tmp/claude-501/one", defaults: defaults)
        let moved = ActionApproval.isApproved(cardID: "x", action: action, repo: "/private/tmp/claude-501/two", defaults: defaults)
        let noRepo = ActionApproval.isApproved(cardID: "x", action: action, repo: nil, defaults: defaults)
        defaults.removePersistentDomain(forName: suite)
        checks.check(17, same && !moved && !noRepo, "an approval holds for the same text and folder only; another folder or no repo asks again")
    }

    // MARK: 18 Link schemes

    private static func checkLinks(_ checks: Checks) {
        let allowed = ["https://example.com", "http://example.com", "obsidian://open?vault=brain"]
        let refused = ["file:///etc/hosts", "javascript:alert(1)", "mailto:a@b.c", "ssh://host", "x-apple.systempreferences:"]
        let allowedOK = allowed.allSatisfy { URL(string: $0).map(SafeLink.isAllowed) == true }
        let refusedOK = refused.allSatisfy { URL(string: $0).map(SafeLink.isAllowed) != true }
        checks.check(18, allowedOK && refusedOK, "SafeLink opens http, https and obsidian only")
        let added = AddLinkPopover.url(from: "obsidian://open?vault=brain") != nil
            && AddLinkPopover.url(from: "example.com/x")?.scheme == "https"
            && AddLinkPopover.url(from: "localhost:3000") == nil
        let blocked = ["file:///etc/hosts", "javascript:alert(1)", "mailto:a@b.c"].allSatisfy {
            AddLinkPopover.url(from: $0) == nil && AddLinkPopover.refusal(for: $0) != nil
        }
        checks.check(18, added && blocked && AddLinkPopover.refusal(for: "example.com") == nil,
                     "Add link takes https and obsidian, refuses file:, javascript:, mailto: with a message")
    }

    // MARK: 19 -seedFolder stays in the scratch folder

    private static func checkSeedFolderArgument(_ checks: Checks) {
        let inside = SeedFolder.scratchFolder("/private/tmp/claude-501/orbit-seed") != nil
        let outside = [NSHomeDirectory() + "/brain/cards", "/private/tmp/claude-501/../x", "/private/tmp/claude-5010/x", "/private/tmp/claude-501"]
            .allSatisfy { SeedFolder.scratchFolder($0) == nil }
        checks.check(19, inside && outside, "-seedFolder is used only under /private/tmp/claude-501/")
    }

    // MARK: 20 Seed cards point at scratch folders and harmless commands

    private static func checkSeedRepos(seed: URL, _ checks: Checks) {
        let cards = markdownFiles(in: seed).map { CardParser.parse(read($0), id: $0.deletingPathExtension().lastPathComponent) }
        let prefix = SeedFolder.repos.path(percentEncoded: false) + "/"
        let repos = cards.compactMap(\.repo).allSatisfy { $0.hasPrefix(prefix) || $0.hasPrefix("/nonexistent/") }
        let runs = cards.flatMap(\.actions).allSatisfy { $0.run.hasPrefix("echo ") || $0.run.hasPrefix("read ") }
        checks.check(20, repos && runs, "seed repos sit under \(prefix); seed actions only echo or read")
    }

    // MARK: 21 Same-value edits are quiet

    private static func checkUnchanged(seed: URL, _ checks: Checks) {
        let fileManager = FileManager.default
        do {
            if fileManager.fileExists(atPath: fixesFolder.path()) { try fileManager.removeItem(at: fixesFolder) }
            try fileManager.createDirectory(at: fixesFolder, withIntermediateDirectories: true)
            try fileManager.copyItem(at: seed.appending(path: "edge/edge.md"), to: fixesFolder.appending(path: "edge.md"))
        } catch {
            checks.check(21, false, "could not set up \(fixesFolder.path()): \(error.localizedDescription)")
            return
        }
        guard let defaults = UserDefaults(suiteName: defaultsSuite) else { return }
        let store = CardStore(folder: fixesFolder, defaults: defaults)
        waitLoaded(store)
        guard let step = store.card("edge")?.openSteps.first(where: { $0.title == "Indented note step" }) else {
            checks.check(21, false, "no 'Indented note step' in edge")
            return
        }
        let before = read(store.fileURL("edge"))
        let unchanged = storeError { try store.edit("edge", .setStepOwner(title: step.title, step.owner)) }
        let missing = storeError { try store.edit("edge", .setStepOwner(title: "No such step", .you)) }
        let duplicate = storeError { try store.edit("edge", .replaceStep(drop: step.title, add: "Same title", owner: .you)) }
        checks.check(21, unchanged == .unchanged && missing == .notFound && duplicate == .duplicateTitle
                     && read(store.fileURL("edge")) == before,
                     "same value throws unchanged (quiet in the UI), a missing step notFound, a refused cap add duplicateTitle; nothing written")
    }

    private static func storeError(_ body: () throws -> Void) -> CardStoreError? {
        do {
            try body()
            return nil
        } catch {
            return error as? CardStoreError
        }
    }
}
#endif
