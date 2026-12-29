#if DEBUG
import Foundation
import OrbitCore

/// Every kind of line Orbit reports as not read, and every kind it must stay silent about.
@MainActor
extension RoundTrip {
    static func checkSkipped(seed: URL) -> Bool {
        print("== Lines not read")
        let checks = Checks()
        checkSkippedSeeds(seed, checks)
        checkFlagged(checks)
        checkSilent(checks)
        return checks.ok
    }

    private static func skipped(_ body: String, fields: String = "") -> [SkippedLine] {
        CardParser.parse("---\nname: Test\n\(fields)---\n\n\(body)", id: "test").skipped
    }

    private static func checkSkippedSeeds(_ seed: URL, _ checks: Checks) {
        for url in markdownFiles(in: seed) + [seed.appending(path: "edge/edge.md")] {
            let name = url.lastPathComponent
            let found = CardParser.parse(read(url), id: name).skipped
            let expected = name == "odd.md" ? ["* [ ] Odd bullet that is not a step", "- not a dated line"] : []
            checks.check(30, found.map(\.text) == expected, "\(name): \(expected.count) lines not read, found \(found.map(\.text))")
        }
        let odd = CardParser.parse(read(seed.appending(path: "odd.md")), id: "odd").skipped
        let lines = read(seed.appending(path: "odd.md")).components(separatedBy: "\r\n")
        checks.check(30, odd.allSatisfy { lines[$0.number - 1] == $0.text }, "line numbers point at the lines in a CRLF file")
    }

    private static func checkFlagged(_ checks: Checks) {
        typealias Reason = SkippedLine.Reason
        let sections: [(String, String, Reason)] = [
            ("Roadmap", "* [ ] Star step", .shape), ("Roadmap", "- [] No space in the box", .shape),
            ("Roadmap", "- Plain bullet", .shape), ("Roadmap", "1. Numbered", .shape), ("Roadmap", "-[ ] No space", .shape),
            ("Log", "- Shipped it", .logDate), ("Log", "- **2026-12-11** Shipped", .shape), ("Log", "- 2026-12-11: colon", .shape), ("Log", "- 2026-12-11", .shape),
            ("Log", "* 2026-12-11 Star", .shape), ("Log", "2026-12-11 No dash", .shape), ("Log", "- 2026-02-30 No such day", .noSuchDay),
            ("Links", "- Docs https://example.com", .shape), ("Links", "- [Docs](https://example.com) the docs", .shape),
            ("Links", "[Docs](https://example.com)", .shape), ("Links", "https://example.com", .shape),
            ("Accounts", "- GitHub SerhiiBoo", .shape), ("Accounts", "* GitHub: SerhiiBoo", .shape),
            ("Services", "* Resend · codes · $0", .shape),
            ("Services", "- Resend · codes · free", .price("free", losesStart: false)),
            ("Services", "- Resend · codes · $25", .price("$25", losesStart: false)),
            ("Services", "- Resend · codes · $25/month", .price("$25/month", losesStart: false)),
            ("Services", "- Resend · codes · €5/mo", .price("€5/mo", losesStart: false)),
            ("Services", "- Resend · codes · from 2026-12 · free (100 a day)", .price("free (100 a day)", losesStart: true)),
            ("Services", "- Resend · codes · $25/mo · from 2026-12", .priceNotLast),
            ("Services", "- Resend · codes · from Dec 2026 · $25/mo", .month("from Dec 2026")),
            ("Services", "- Resend · codes · stopped 2026-9 · $25/mo", .month("stopped 2026-9")),
            ("Services", "- Resend · from 2026-12 · codes · $25/mo", .tooEarly("from 2026-12")),
            ("Services", "- Resend · from 2026-12 · codes", .tooEarly("from 2026-12")),
            ("Services", "- Dom · site · from 2025-12 · $8 yearly", .price("$8 yearly", losesStart: true)),
            ("Services", "- Dom · site · from 2025-12 · ~$8/yr", .price("~$8/yr", losesStart: true)),
            ("Services", "- Dom · site · from 2025-12 · 8 USD/yr", .price("8 USD/yr", losesStart: true)),
            ("Services", "- Resend · codes · from Sept 2026 · $25/mo", .month("from Sept 2026")),
            ("Services", "- Claude · split by work · coding · $100/mo", .tooEarly("split by work")),
            ("Services", "- Resend · codes · $25 per month (team)", .price("$25 per month (team)", losesStart: false)),
        ]
        for (name, line, reason) in sections {
            let found = skipped("## \(name)\n\(line)\n")
            checks.check(31, found.map(\.reason) == [reason] && found.first?.text == line && found.first?.place == name,
                         "\(name): \(line) → \(found.map(\.reason))")
        }
        let cut = skipped("## Roadmap\n- [ ] Step @you\n  note\n\n  lost note\n  more\n- [ ] Next @you\n")
        checks.check(31, cut.map(\.reason) == [.cutOff] && cut.first?.text == "  lost note", "a step's note after an empty line, once")
        let twice = skipped("## Log\n- 2026-12-11 One\n\n## Links\n\n## Log\n- 2026-12-12 Two\n")
        checks.check(31, twice.map(\.reason) == [.secondSection] && twice.first?.number == 10, "a second Log section, at its heading")

        let fields: [(String, String, Reason)] = [
            ("status: paused", "status", .status("paused")), ("updated: yesterday", "updated", .updated),
            ("updated: 2026-13-40", "updated", .noSuchDay), ("devices: iPhone Air, Mac", "devices", .list),
            ("devices: iPhone, Serhii's Mac", "devices", .list), ("shared: \"github\", \"claude\"", "shared", .list),
            ("shared: [a, b],", "shared", .list), ("shared: [a,\n  b]", "shared", .list),
            ("shared:\n  - github\n  - claude", "shared", .nested), ("devices:\n- Mac", "devices", .nested),
            ("state: >\n  Two lines", "state", .nested),
            ("actions:\n  - id: ship\n    title: Ship", "actions", .action), ("actions:\n  - title: Ship\n    run: make ship", "actions", .action),
            ("actions:\n- id: ship\n  run: make ship", "actions", .nested),
            ("actions:\n  - id: a\n    run: x\n\n  - id: b\n    run: y", "actions", .nested),
        ]
        for (text, place, reason) in fields {
            let found = skipped("", fields: text + "\n")
            checks.check(32, found.map(\.reason) == [reason] && found.first?.place == place,
                         "\(text.replacingOccurrences(of: "\n", with: "⏎")) → \(found.map(\.reason))")
        }
    }

    private static func checkSilent(_ checks: Checks) {
        let sections: [(String, String)] = [
            ("Ideas", "* anything\n- goes\n  here"), ("Notes", "* star\nprose\n  - sub\n## Notes\n- again"),
            ("Roadmap", "- [ ] No owner\n- [x] Done @agents 📌\n  Why line\n  - [ ] sub-step\n  - [x] done sub-step\n  https://example.com\n\n- [ ] Next @you"),
            ("Roadmap", "Some prose.\n### Later\n<!-- comment -->\n---\n- - -\n- \n- [ ]\n\n  indented prose"),
            ("Log", "- 2026-12-11 Shipped\n  more about it\n\nOlder lines are in the note."),
            ("Links", "- [Docs](https://example.com) #pin\n- https://example.com\n- [Note](obsidian://open?vault=brain)"),
            ("Accounts", "- GitHub: SerhiiBoo\n\nNames only."),
            ("Services", "- Resend · codes · ?\n- Resend · sign-in emails\n- Resend\n- Host · about 20 bucks\n- API · $5 credit"),
            ("Services", "- A · x · from 2025-10 · $0 to 2026-05 · stopped 2026-08 · $25/mo\n- `c` C · x · split by work · from 2026-02 · $125/mo"),
            ("Services", "- Development · first commit 2026-09-14 · from 2026-09 · $0\n- A · from Apple · $99/yr"),
            ("Services", "- Host · from build 1200 · $0\n- D · from Vivi 2026 · $0\n- E · $200 a month credit\n- F · $5 per 1M tokens"),
            ("Links", "- none yet\n- TBD"), ("Accounts", "- None"),
            ("Links", "- None.\n- (none)\n- none for now"), ("Accounts", "- No accounts yet"),
            ("Log", "\n## Links\n\n## Log\n\n"),
        ]
        for (name, body) in sections {
            let found = skipped("Intro text.\n- a bullet\n\n## \(name)\n\(body)\n")
            checks.check(33, found.isEmpty, "silent: \(name) \(body.replacingOccurrences(of: "\n", with: "⏎")) \(found.map(\.text))")
        }
        let fields = [
            "status:\nupdated:\nshared: []\ndevices: Mac\nactions: []", "status: Active   # active | resting",
            "note: projects/vivi.md", "note: projects/vivi.md\n  - under it", "custom_field: kept\nother:\n  - a\n  b: c", "# a comment\nactions:\n  # note: later\n  - id: a\n    run: x\n  # end",
            "devices: \"iPhone, black\"", "devices: 'iPhone, black'   # one", "devices: [iPhone Air, Mac]\nshared: [github]\n\nstate: Fine, thanks",
        ]
        for text in fields {
            let found = skipped("", fields: text + "\n")
            checks.check(33, found.isEmpty, "silent: \(text.replacingOccurrences(of: "\n", with: "⏎")) \(found.map(\.text))")
        }
    }
}
#endif
