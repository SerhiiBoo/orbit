#if DEBUG
import AppKit
import OrbitCore

/// `-seed -actionCheck`: drives the approval gate and the command runner through the model,
/// on the scratch seed copy, with only the `hang` action and a `sleep` action added to that copy.
/// Never runs any other card action. Then checks the model's cap and notes guards on the same copy.
@MainActor
enum ActionCheck {
    static let cardID = "overfull"
    static let workFolder = URL(filePath: "/private/tmp/claude-501/orbit-action")
    static let allowed: Set<String> = ["hang", "sleep"]
    static let sleepRun = "sleep 37; echo after"
    static let timeout: TimeInterval = 8

    static func run(_ model: AppModel) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        var ok = true
        func check(_ passed: Bool, _ label: String) {
            ok = ok && passed
            print("\(passed ? "OK" : "FAIL") \(label)")
        }
        print("== Action check on \(model.store.fileURL(cardID).path())")
        guard let hang = model.card(cardID)?.actions.first(where: { $0.id == "hang" }) else {
            print("FAIL no hang action in \(cardID)")
            exit(1)
        }
        let runner = model.runner(cardID)
        func approved() -> ActionApproval.Approved? {
            ActionApproval.approved(cardID: cardID, actionID: "hang", defaults: model.defaults)
        }

        // 1. First run asks.
        check(approved() == nil, "no approval stored before the first run")
        model.requestRun(cardID, hang)
        check(model.panel == .approve("hang") && !runner.isRunning, "first run opens the approval sheet, nothing runs")

        // 2. OK on a card whose folder is missing: fails at once, no process.
        model.approveAndRun(cardID, hang)
        check(approved() == .init(run: "read x", folder: "/nonexistent/overfull"),
              "OK stores the exact command text and folder in the seed defaults: \(String(describing: approved()))")
        check(runner.state == .finished(ok: false, tail: ["Folder not found: /nonexistent/overfull"]), "missing folder ends as failed: \(runner.state)")
        let domain = Bundle.main.bundleIdentifier ?? ""
        let own = UserDefaults.standard.persistentDomain(forName: domain) ?? [:]
        check(!domain.isEmpty && !own.keys.contains { $0.hasPrefix("orbit.approved.") }, "no approval written to \(domain)")

        // 3. Point the card copy at a scratch folder and add the sleep action, as an outside edit would.
        guard prepareCopy(model) else {
            print("FAIL could not edit the seed copy")
            exit(1)
        }
        check(wait(timeout) { model.card(cardID)?.repo == workFolder.path() }, "card reloaded with the scratch folder")

        // 4. Same text in another folder asks again; once approved, `read x` reads end of file and fails without hanging.
        model.panel = nil
        model.requestRun(cardID, hang)
        check(model.panel == .approve("hang") && !runner.isRunning, "same command in a changed folder asks again")
        let started = Date()
        model.approveAndRun(cardID, hang)
        let ended = wait(timeout) { !runner.isRunning }
        let seconds = Date().timeIntervalSince(started)
        check(ended && runner.state.isFailed, String(format: "hang finished in %.2f s as failed", seconds))
        print("   hang output tail: \(runner.state.tail)")
        if !ended { runner.stop() }
        model.requestRun(cardID, hang)
        check(model.panel == nil, "approved command in its approved folder runs without asking")
        if !wait(timeout, { !runner.isRunning }) { runner.stop() }

        // 5. A new action asks first; Stop ends it.
        guard let sleep = model.card(cardID)?.actions.first(where: { $0.id == "sleep" }), allowed.contains(sleep.id) else {
            print("FAIL no sleep action after the edit")
            exit(1)
        }
        model.requestRun(cardID, sleep)
        check(model.panel == .approve("sleep") && !runner.isRunning, "new action opens the approval sheet")
        model.approveAndRun(cardID, sleep)
        _ = wait(1) { false }
        check(runner.isRunning, "sleep is running after 1 s")
        let stopAt = Date()
        runner.stop()
        let stopped = wait(timeout) { !runner.isRunning }
        check(stopped && runner.state.isFailed, String(format: "Stop ended it in %.2f s: \(runner.state)", Date().timeIntervalSince(stopAt)))
        check(!runner.output.contains("after"), "the rest of the command line did not run after Stop")
        let left = RepoInfo.output(of: URL(filePath: "/usr/bin/pgrep"), arguments: ["-f", "^sleep 37$"], timeout: 3)
        check(left == nil, "no sleep left behind (pgrep: \(left ?? "none"))")

        // 6. A changed command text asks again.
        let changed = CardAction(id: "hang", title: hang.title, run: "read y")
        model.panel = nil
        model.requestRun(cardID, changed)
        check(model.panel == .approve("hang") && !runner.isRunning, "changed command text asks again")
        model.panel = nil

        // 7. Cap and notes guards in the model.
        let guards = GuardResults()
        Snapshot.pump(timeout: 10) { guards.list = await checkGuards(model) }
        for (passed, label) in guards.list { check(passed, label) }
        check(!guards.list.isEmpty, "cap and notes checks ran")

        print(ok ? "ACTION CHECK PASSED" : "ACTION CHECK FAILED")
        exit(ok ? 0 : 1)
    }

    /// Reopen past the cap, a refused cap add, and notes changed in another app, on the overfull copy.
    private static func checkGuards(_ model: AppModel) async -> [(Bool, String)] {
        var results: [(Bool, String)] = []
        let file = model.store.fileURL(cardID)
        let before = RoundTrip.read(file)

        await model.toggleStep(cardID, title: "Old step done")
        results.append((model.panel == .cap("Old step done") && model.capReopens && RoundTrip.read(file) == before,
                        "reopening a done step at 11 open opens the cap sheet, nothing written"))
        await model.resolveCap(cardID, newTitle: "Old step done", choice: .drop("Step eleven"))
        let reopened = model.card(cardID)
        results.append((model.panel == nil && reopened?.openSteps.contains { $0.title == "Old step done" } == true
                        && reopened?.openSteps.contains { $0.title == "Step eleven" } == false && model.editError == nil,
                        "Drop in the reopen sheet drops 'Step eleven' and reopens 'Old step done' in one write"))

        let beforeAdd = RoundTrip.read(file)
        model.capReopens = false
        await model.resolveCap(cardID, newTitle: "Step one", choice: .drop("Step two"))
        results.append((model.editError == "There is already an open step with that name." && RoundTrip.read(file) == beforeAdd,
                        "a cap Drop whose add is refused keeps the dropped step: nothing written"))
        model.editError = nil

        let notes = model.card(cardID)?.notes ?? []
        let beforeNotes = RoundTrip.read(file)
        await model.saveNotes(cardID, opened: ["Notes as they were"], lines: ["Typed note"])
        results.append((model.editError == AppModel.notesChanged && RoundTrip.read(file) == beforeNotes,
                        "notes changed since the editor opened: save refused with '\(AppModel.notesChanged)'"))
        model.editError = nil
        await model.saveNotes(cardID, opened: notes, lines: notes + ["Typed note"])
        results.append((model.editError == nil && model.card(cardID)?.notes == notes + ["Typed note"],
                        "notes unchanged since the editor opened: save written"))
        await model.toggleStep(cardID, title: "Step one")
        results.append((model.editError == nil && model.panel == nil, "ticking an open step at the cap needs no sheet"))
        return results
    }

    /// Rewrites the scratch copy only: repo → the scratch folder, plus a `sleep` action.
    private static func prepareCopy(_ model: AppModel) -> Bool {
        let file = model.store.fileURL(cardID)
        // The store resolves /private/tmp to /tmp.
        guard file.path().contains("/tmp/claude-501/orbit-seed/"),
              (try? FileManager.default.createDirectory(at: workFolder, withIntermediateDirectories: true)) != nil,
              let text = try? String(contentsOf: file, encoding: .utf8) else { return false }
        let edited = text
            .replacingOccurrences(of: "repo: /nonexistent/overfull", with: "repo: \(workFolder.path())")
            .replacingOccurrences(
                of: "    run: read x\n",
                with: "    run: read x\n  - id: sleep\n    title: Wait\n    run: \(sleepRun)\n"
            )
        return (try? edited.write(to: file, atomically: true, encoding: .utf8)) != nil
    }

    /// Pumps the main run loop until `done` or the timeout; true when done.
    private static func wait(_ seconds: TimeInterval, _ done: () -> Bool) -> Bool {
        let start = Date()
        while Date().timeIntervalSince(start) < seconds {
            if done() { return true }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        return done()
    }
}

@MainActor
private final class GuardResults {
    var list: [(Bool, String)] = []
}

private extension CommandRunner.State {
    var isFailed: Bool {
        if case .finished(false, _) = self { return true }
        return false
    }

    var tail: [String] {
        if case .finished(_, let tail) = self { return tail }
        return []
    }
}
#endif
