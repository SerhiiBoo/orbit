#if DEBUG
import AppKit
import OrbitCore

/// `-roundtrip`: checks the card format on the seed cards and prints what it finds, then quits.
/// Runs without `NSApp.run()`, so no window and no focus change.
@MainActor
enum RoundTrip {
    static let scratch = URL(filePath: "/private/tmp/claude-501/orbit-roundtrip")

    static func run() -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        guard let seed = Bundle.main.url(forResource: "SeedCards", withExtension: nil) else {
            print("FAIL no SeedCards in the bundle")
            exit(1)
        }
        var ok = checkSeedFiles(in: seed)
        ok = checkEdits(seed: seed) && ok
        ok = checkOdd(seed: seed) && ok
        ok = checkStore(seed: seed) && ok
        ok = checkCosts(seed: seed) && ok
        ok = checkRepoInfo() && ok
        ok = checkReview(seed: seed) && ok
        ok = checkFixes(seed: seed) && ok
        ok = checkServiceLines() && ok
        ok = checkBills(seed: seed) && ok
        ok = checkHistory() && ok
        ok = checkRenewals() && ok
        ok = checkHistoryEdits(seed: seed) && ok
        ok = checkSkipped(seed: seed) && ok
        ok = checkRename() && ok
        print(ok ? "ROUNDTRIP PASSED" : "ROUNDTRIP FAILED")
        exit(ok ? 0 : 1)
    }

    // MARK: No-edit write

    private static func checkSeedFiles(in seed: URL) -> Bool {
        print("== Parse and write back with no edit")
        var ok = true
        for url in markdownFiles(in: seed) {
            let text = read(url)
            let card = CardParser.parse(text, id: url.deletingPathExtension().lastPathComponent)
            let written = CardWriter.rewrite(text)
            if written == text {
                print("OK \(url.lastPathComponent)  (\(summary(card)))")
            } else {
                ok = false
                print("DIFF \(url.lastPathComponent) line \(firstDifferentLine(text, written))")
            }
        }
        return ok
    }

    private static func summary(_ card: Card) -> String {
        let unknownPrices = card.services.filter { $0.price == .unknown }.count
        return "name \(card.name.isEmpty ? "-" : card.name), \(card.openSteps.count) open, \(card.doneSteps.count) done, "
            + "\(card.links.filter(\.pinned).count) pinned (\(card.pinnedLinks.count) shown), \(card.log.count) log, "
            + "\(card.services.count) services (\(unknownPrices) set price), \(card.actions.count) actions, "
            + "accent \(card.accent.isEmpty ? "-" : card.accent)"
    }

    // MARK: Edits

    private static func checkEdits(seed: URL) -> Bool {
        print("== Each edit applied once to a copy of vivi.md (diff lines; L = line number)")
        let original = read(seed.appending(path: "vivi.md"))
        let originalNotes = CardParser.parse(original, id: "vivi").notes
        try? FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        var ok = true
        for (index, (name, edit)) in viviEdits.enumerated() {
            let result = CardWriter.apply(edit, to: original)
            try? result.write(to: scratch.appending(path: "vivi-\(index + 1)-\(name).md"), atomically: true, encoding: .utf8)
            print("-- \(name)")
            let diff = diffLines(original, result)
            diff.forEach { print("   \($0)") }
            if diff.isEmpty {
                ok = false
                print("   NO CHANGE")
            }
            let notesKept = CardParser.parse(result, id: "vivi").notes == originalNotes
            if name != "setNotes", !notesKept {
                ok = false
                print("   NOTES CHANGED")
            }
        }
        return ok
    }

    private static let viviEdits: [(String, CardEdit)] = {
        let resend = URL(string: "https://resend.com")!
        return [
            ("toggleStep", .toggleStep(title: "Personal-data reductions (server migration + app build)")),
            ("toggleStep-reopen", .toggleStep(title: "Server retention sweep live")),
            ("addStep", .addStep(title: "Write the 1.0 release notes", owner: .agents)),
            ("dropStep", .dropStep(title: "Decide store screenshots")),
            ("mergeStep", .mergeStep(newTitle: "Ask for review screenshots", into: "Fill the App Review contact")),
            ("moveStep", .moveStep(title: "Press Submit to App Review", toOpenIndex: 1)),
            ("setStepOwner", .setStepOwner(title: "Business, products, screenshots, review contact", .you)),
            ("setStepNote", .setStepNote(title: "Personal-data reductions (server migration + app build)", "Migration first, then the app build.")),
            ("setStepNote-clear", .setStepNote(title: "Finish App Store Connect Business setup", nil)),
            ("setStepLink", .setStepLink(title: "Decide store screenshots", URL(string: "https://example.com/shots"))),
            ("setStepLink-clear", .setStepLink(title: "Create the 3 Plus products", nil)),
            ("addLink", .addLink(CardLink(title: "TestFlight", url: URL(string: "https://appstoreconnect.apple.com/apps")!, pinned: false))),
            ("setPinned", .setPinned(url: resend, true)),
            ("setPinned-off", .setPinned(url: URL(string: "https://dash.cloudflare.com")!, false)),
            ("replacePins", .replacePins(drop: [URL(string: "https://dash.cloudflare.com")!], pin: resend)),
            ("setLinkOrder", .setLinkOrder([URL(string: "https://vivipets.app")!, URL(string: "https://appstoreconnect.apple.com")!])),
            ("changePrice", .changePrice(service: "Supabase", .monthly(30), from: month("2026-05"))),
            ("addService", .addService(ServiceLine(name: "Sentry", purpose: "crash reports", price: .free))),
            ("setShared", .setShared(id: "github", uses: true)),
            ("setShared-off", .setShared(id: "cloudflare", uses: false)),
            ("setNotes", .setNotes(["Ask Albina for a fresh Luna photo before the screenshot round.", "Second note."])),
        ]
    }()

    // MARK: Odd file

    /// Edits on the CRLF file with no trailing newline must keep both.
    private static func checkOdd(seed: URL) -> Bool {
        print("== Edits on odd.md (CRLF, no trailing newline)")
        let original = read(seed.appending(path: "odd.md"))
        var text = original
        let edits: [CardEdit] = [
            .toggleStep(title: "Feed the cat 🐈"),
            .addStep(title: "New step 🚀", owner: .you),
            .moveStep(title: "Step without owner", toOpenIndex: 0),
            .setPinned(url: URL(string: "https://bare.example.com")!, true),
            .changePrice(service: "Thing", .yearly(30), from: month("2026-05")),
            .setNotes(["Changed note 📝"]),
        ]
        for edit in edits { text = CardWriter.apply(edit, to: text) }
        try? text.write(to: scratch.appending(path: "odd-edited.md"), atomically: true, encoding: .utf8)
        diffLines(original, text).forEach { print("   \($0)") }
        let bytes = Array(text.utf8)
        let bareLF = bytes.indices.filter { bytes[$0] == 0x0A && ($0 == 0 || bytes[$0 - 1] != 0x0D) }.count
        let keptIdeas = text.contains("## Ideas 💡\r\n- An unknown section Orbit must keep byte for byte.\r\n  - nested bullet\r\n")
        let ok = bareLF == 0 && !text.hasSuffix("\n") && keptIdeas
        print(ok ? "OK odd.md edits: CRLF kept, no trailing newline kept, unknown section kept"
                 : "FAIL odd.md edits: bare LF \(bareLF), trailing newline \(text.hasSuffix("\n")), unknown section kept \(keptIdeas)")
        return ok
    }

    // MARK: Helpers

    static func markdownFiles(in folder: URL) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path())) ?? []
        return names.filter { $0.hasSuffix(".md") }.sorted().map { folder.appending(path: $0) }
    }

    static func read(_ url: URL) -> String {
        (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    private static func lines(_ text: String) -> [String] {
        text.components(separatedBy: "\n")
    }

    private static func firstDifferentLine(_ a: String, _ b: String) -> Int {
        let left = lines(a), right = lines(b)
        let same = zip(left, right).prefix { $0 == $1 }.count
        return same + 1
    }

    /// Lines removed and added, from a longest-common-subsequence diff: `-L12 old` (old line number),
    /// `+L12 new` (new line number). A moved block shows as removed in one place and added in another.
    static func diffLines(_ old: String, _ new: String) -> [String] {
        let a = lines(old), b = lines(new)
        var common = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            for j in stride(from: b.count - 1, through: 0, by: -1) {
                common[i][j] = a[i] == b[j] ? common[i + 1][j + 1] + 1 : max(common[i + 1][j], common[i][j + 1])
            }
        }
        var result: [String] = []
        var i = 0, j = 0
        while i < a.count || j < b.count {
            if i < a.count, j < b.count, a[i] == b[j] {
                i += 1
                j += 1
            } else if j < b.count, i == a.count || common[i][j + 1] >= common[i + 1][j] {
                result.append("+L\(j + 1) \(show(b[j]))")
                j += 1
            } else {
                result.append("-L\(i + 1) \(show(a[i]))")
                i += 1
            }
        }
        return result
    }

    private static func show(_ line: String) -> String {
        line.hasSuffix("\r") ? String(line.dropLast()) + "⏎CR" : line
    }
}
#endif
