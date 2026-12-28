#if DEBUG
import Foundation
import OrbitCore

/// One check per review finding, on `SeedCards/edge/edge.md`. Prints `OK <n> …` or `FAIL <n> …`.
/// edge.md sits in a subfolder so the other checks and `-seed` screens don't load it.
@MainActor
extension RoundTrip {
    final class Checks {
        private(set) var ok = true

        func check(_ number: Int, _ passed: Bool, _ label: String) {
            ok = ok && passed
            print("\(passed ? "OK" : "FAIL") \(number) \(label)")
        }
    }

    static func checkReview(seed: URL) -> Bool {
        print("== Review findings on edge/edge.md")
        let edgeURL = seed.appending(path: "edge/edge.md")
        let text = read(edgeURL)
        let checks = Checks()
        checks.check(0, !text.isEmpty && CardWriter.rewrite(text) == text, "edge.md written back with no edit is byte for byte the same")
        checkNotes(text, checks)
        checkDuplicates(text, checks)
        checkPrice(text, checks)
        checkOneLine(text, checks)
        checkPinSelector(text, checks)
        checkNoteIndent(text, checks)
        checkReopenPinned(text, checks)
        checkLinkTitles(text, checks)
        checkReviewStore(seed: seed, checks)
        checkReviewCosts(seed: seed, checks)
        checkReviewRepo(checks)
        return checks.ok
    }

    // MARK: 1 Notes

    private static func checkNotes(_ text: String, _ checks: Checks) {
        let more = ["First changed", "Second note", "Idea one", "Fourth note"]
        let grown = CardWriter.apply(.setNotes(more), to: text)
        checks.check(1, CardParser.parse(grown, id: "edge").notes == more && notesOther(grown) == notesOther(text),
                     "setNotes with more notes: bullets replaced in order, new one after the last; sub-bullet, paragraph, ### Ideas, blank lines kept")
        let fewer = CardWriter.apply(.setNotes(["Only note"]), to: text)
        checks.check(1, CardParser.parse(fewer, id: "edge").notes == ["Only note"] && notesOther(fewer) == notesOther(text),
                     "setNotes with fewer notes: extra bullets removed, every other Notes line kept")
    }

    /// The Notes section's lines that are not top-level bullets, in order.
    private static func notesOther(_ text: String) -> [String] {
        let all = text.components(separatedBy: "\n")
        guard let start = all.firstIndex(of: "## Notes") else { return [] }
        let body = all[(start + 1)...].prefix { !$0.hasPrefix("## ") }
        return body.filter { !$0.hasPrefix("- ") }
    }

    // MARK: 3 Duplicate titles

    private static func checkDuplicates(_ text: String, _ checks: Checks) {
        let added = CardWriter.apply(.addStep(title: "Same title", owner: .agents), to: text)
        let merged = CardWriter.apply(.mergeStep(newTitle: "Same title", into: "Indented note step"), to: text)
        checks.check(3, added == text && merged == text, "addStep and mergeStep refuse a title an open step already has")

        let toggled = CardParser.parse(CardWriter.apply(.toggleStep(title: "Same title"), to: text), id: "edge")
        let toggledOK = !toggled.openSteps.contains { $0.title == "Same title" }
            && toggled.doneSteps.filter { $0.title == "Same title" }.count == 2
        checks.check(3, toggledOK, "toggleStep finds the open 'Same title', not the done one above it")

        let dropped = CardParser.parse(CardWriter.apply(.dropStep(title: "Same title"), to: text), id: "edge")
        let droppedOK = !dropped.openSteps.contains { $0.title == "Same title" }
            && dropped.doneSteps.contains { $0.title == "Same title" }
        let owned = CardParser.parse(CardWriter.apply(.setStepOwner(title: "Same title", .agents), to: text), id: "edge")
        let ownedOK = owned.openSteps.first { $0.title == "Same title" }?.owner == .agents
            && owned.doneSteps.first { $0.title == "Same title" }?.owner == .agents
        let ownedLine = CardWriter.apply(.setStepOwner(title: "Same title", .agents), to: text).contains("- [ ] Same title @agents")
        checks.check(3, droppedOK && ownedOK && ownedLine, "dropStep and setStepOwner act on the open step first")
    }

    // MARK: 5 Price on a line without a price part

    private static func checkPrice(_ text: String, _ checks: Checks) {
        let resend = CardWriter.apply(.changePrice(service: "Resend", .monthly(20), from: month("2026-05")), to: text)
        let figma = CardWriter.apply(.changePrice(service: "Figma", .yearly(144), from: month("2026-05")), to: text)
        let parsed = CardParser.parse(text, id: "edge").services.first { $0.name == "Resend" }
        checks.check(5, resend.contains("\n- Resend · sign-in emails · from 2026-05 · $20/mo\n")
                     && figma.contains("\n- Figma · design files · from 2026-05 · $144/yr\n")
                     && parsed?.purpose == "sign-in emails" && parsed?.price == .unknown,
                     "changePrice appends to '- Resend · sign-in emails', replaces a real price part")
    }

    // MARK: 6 Line breaks in titles, notes and link titles

    private static func checkOneLine(_ text: String, _ checks: Checks) {
        let step = CardWriter.apply(.addStep(title: "Line one\nline two\r\nthree", owner: .agents), to: text)
        let merged = CardWriter.apply(.mergeStep(newTitle: "Merged\rtitle", into: "Indented note step"), to: text)
        let notes = CardWriter.apply(.setNotes(["Note\nwith break", "Second note", "Idea one"]), to: text)
        let link = CardWriter.apply(.addLink(CardLink(title: "Two\nlines", url: URL(string: "https://example.com/two")!, pinned: false)), to: text)
        let service = CardWriter.apply(.addService(ServiceLine(name: "New\nservice", purpose: "a\r\nb", price: .free)), to: text)
        checks.check(6, step.contains("\n- [ ] Line one line two three @agents\n")
                     && merged.contains("\n    Merged title\n")
                     && notes.contains("\n- Note with break\n")
                     && link.contains("\n- [Two lines](https://example.com/two)\n")
                     && service.contains("\n- New service · a b · $0\n"),
                     "line breaks in step titles, merge titles, notes, link titles and services become one space")
    }

    // MARK: 8 Pin with U+FE0F

    private static func checkPinSelector(_ text: String, _ checks: Checks) {
        let step = CardParser.parse(text, id: "edge").steps.first { $0.title == "Pinned with selector" }
        let hasSelector = text.unicodeScalars.contains("\u{FE0F}")
        checks.check(8, hasSelector && step?.pinned == true, "'📌' + U+FE0F reads as pinned, title without the pin")
    }

    // MARK: 9 Note indent

    private static func checkNoteIndent(_ text: String, _ checks: Checks) {
        let kept = CardWriter.apply(.setStepNote(title: "Indented note step", "New note\r\nsecond line"), to: text)
        let fresh = CardWriter.apply(.setStepNote(title: "Pinned with selector", "Fresh note"), to: text)
        let link = CardWriter.apply(.setStepLink(title: "Pinned with selector", URL(string: "https://example.com/p")), to: fresh)
        checks.check(9, kept.contains("\n    New note\n    second line\n    https://example.com/four\n")
                     && fresh.contains("\u{1F4CC}\u{FE0F}\n  Fresh note\n")
                     && link.contains("\n  Fresh note\n  https://example.com/p\n"),
                     "setStepNote keeps the step's 4-space indent, uses 2 spaces when the step has no lines yet")
    }

    // MARK: 10 Reopen a pinned step

    private static func checkReopenPinned(_ text: String, _ checks: Checks) {
        let result = CardWriter.apply(.toggleStep(title: "Done pinned"), to: text)
        let open = CardParser.parse(result, id: "edge").openSteps
        checks.check(10, open.last?.title == "Done pinned" && open.last?.pinned == true && result.contains("- [ ] Done pinned @you 📌\n"),
                     "toggleStep reopens a 📌 step at the end of the open steps and keeps 📌")
    }

    // MARK: 13 Link titles with brackets

    private static func checkLinkTitles(_ text: String, _ checks: Checks) {
        let url = URL(string: "https://example.com/n")!
        let result = CardWriter.apply(.addLink(CardLink(title: "Notes [draft] ](x)", url: url, pinned: false)), to: text)
        let links = CardParser.parse(result, id: "edge").links
        checks.check(13, result.contains("\n- [Notes \\[draft\\] \\](x)](https://example.com/n)\n")
                     && links.contains { $0.title == "Notes [draft] ](x)" && $0.url == url }
                     && links.contains { $0.title == "Docs [beta]" && $0.pinned },
                     "link titles: [ and ] escaped on write, unescaped on read")
    }
}
#endif
