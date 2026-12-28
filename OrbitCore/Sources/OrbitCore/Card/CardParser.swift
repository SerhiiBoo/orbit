import Foundation

/// Reads a card file. Never throws: text it doesn't understand is skipped, missing fields stay empty.
/// Lines it dropped or misread are listed in `Card.skipped`.
public enum CardParser {
    public static func parse(_ text: String, id: String) -> Card {
        let lines = TextLines(text)
        var card = Card(id: id)
        var skipped: [SkippedLine] = []
        if let end = lines.frontmatterEnd {
            applyFrontmatter(lines, 1..<end, to: &card, &skipped)
        }
        card.steps = steps(in: lines, &skipped)
        card.log = log(in: lines, &skipped)
        card.links = links(in: lines, &skipped)
        card.accounts = accounts(in: lines, &skipped)
        card.services = services(in: lines, &skipped)
        card.notes = sectionLines(in: lines, "Notes").map(\.text).compactMap(bullet)
        skipped += secondSections(in: lines)
        card.skipped = skipped.sorted { $0.number < $1.number }
        return card
    }

    // MARK: Frontmatter

    /// A small YAML subset: `key: value`, inline `[a, b]` lists, and the `actions:` list of maps.
    private static func applyFrontmatter(
        _ lines: TextLines, _ range: Range<Int>, to card: inout Card, _ skipped: inout [SkippedLine]
    ) {
        var index = range.lowerBound
        // The known key above the current line, until lines under it were reported once.
        var openKey: String?
        while index < range.upperBound {
            let line = lines[index]
            let number = index + 1
            index += 1
            func skip(_ place: String, _ reason: SkippedLine.Reason) {
                skipped.append(SkippedLine(number: number, place: place, text: line, reason: reason))
            }
            if CardSyntax.isIndented(line) || line.hasPrefix("- ") {
                if let key = openKey, !line.trimmingCharacters(in: .whitespaces).hasPrefix("#") {
                    skip(key, .nested)
                    openKey = nil
                }
                continue
            }
            guard let (key, value) = CardSyntax.keyValue(line) else { continue }
            openKey = CardSyntax.fields.contains(key) ? key : nil
            switch key {
            case "name": card.name = value
            case "status":
                let status = CardStatus(rawValue: value.lowercased())
                card.status = status ?? .active
                if status == nil, !value.isEmpty { skip(key, .status(value)) }
            case "accent": card.accent = value
            case "repo": card.repo = value.isEmpty ? nil : value
            case "note": card.note = value.isEmpty ? nil : value
            case "updated":
                card.updated = CardSyntax.date(value)
                if card.updated == nil, !value.isEmpty { skip(key, .updated) }
                if card.updated != nil, !CardSyntax.isCalendarDay(value) { skip(key, .noSuchDay) }
            case "state": card.state = value
            case "shared", "devices":
                let list = CardSyntax.inlineList(value)
                if key == "shared" { card.shared = list } else { card.devices = list }
                // One quoted value is one name on purpose.
                let isQuoted = line.wholeMatch(of: #/[^:]+:\s*(?:"[^"]*"|'[^']*')\s*(?:#.*)?/#) != nil
                if list == [value], value.contains(","), !isQuoted {
                    skip(key, .list)
                    openKey = nil
                }
            case "actions":
                let start = index
                while index < range.upperBound, CardSyntax.isIndented(lines[index]) { index += 1 }
                card.actions = actions(lines, start..<index, &skipped)
            default: break
            }
        }
    }

    private static func actions(_ lines: TextLines, _ range: Range<Int>, _ skipped: inout [SkippedLine]) -> [CardAction] {
        var result: [CardAction] = []
        var current: [String: String] = [:]
        // First line of the action being read.
        var first: Int?
        func flush() {
            if let id = current["id"], let run = current["run"] {
                result.append(CardAction(id: id, title: current["title"] ?? id, run: run))
            } else if let first {
                skipped.append(SkippedLine(number: first + 1, place: "actions", text: lines[first], reason: .action))
            }
            current = [:]
            first = nil
        }
        for index in range {
            var trimmed = lines[index].trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("- ") {
                flush()
                first = index
                trimmed = String(trimmed.dropFirst(2))
            }
            guard let colon = trimmed.firstIndex(of: ":") else { continue }
            let key = trimmed[..<colon].trimmingCharacters(in: .whitespaces)
            let value = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            current[key] = CardSyntax.unquote(value)
        }
        flush()
        return result
    }

    // MARK: Sections

    private struct Numbered {
        var number: Int
        var text: String

        func skipped(_ place: String, _ reason: SkippedLine.Reason) -> SkippedLine {
            SkippedLine(number: number, place: place, text: text, reason: reason)
        }
    }

    private static func sectionLines(in lines: TextLines, _ name: String) -> [Numbered] {
        guard let section = lines.section(name) else { return [] }
        return section.body.map { Numbered(number: $0 + 1, text: lines[$0]) }
    }

    /// A top-level `- ` bullet without the dash.
    private static func bullet(_ line: String) -> String? {
        line.hasPrefix("- ") ? line.dropFirst(2).trimmingCharacters(in: .whitespaces) : nil
    }

    /// Only the first section with a heading is read; a later one with text in it is reported at its heading.
    private static func secondSections(in lines: TextLines) -> [SkippedLine] {
        CardSyntax.sections.flatMap { name -> [SkippedLine] in
            guard let first = lines.section(name) else { return [] }
            return (first.body.upperBound..<lines.count).filter { heading in
                CardSyntax.heading(lines[heading]) == name
                    && (heading + 1..<lines.count).prefix { CardSyntax.heading(lines[$0]) == nil }
                        .contains { !lines[$0].trimmingCharacters(in: .whitespaces).isEmpty }
            }.map { SkippedLine(number: $0 + 1, place: name, text: lines[$0], reason: .secondSection) }
        }
    }

    private static func steps(in lines: TextLines, _ skipped: inout [SkippedLine]) -> [Step] {
        guard let section = lines.section("Roadmap") else { return [] }
        var result: [Step] = []
        var index = section.body.lowerBound
        // True between a step and the next top-level text: indented lines there were meant for the step.
        var afterStep = false
        while index < section.body.upperBound {
            guard let head = CardSyntax.stepHead(lines[index]) else {
                let line = Numbered(number: index + 1, text: lines[index])
                if CardSyntax.isIndented(line.text) {
                    if afterStep { skipped.append(line.skipped("Roadmap", .cutOff)) }
                    afterStep = false
                } else if !line.text.trimmingCharacters(in: .whitespaces).isEmpty {
                    if CardSyntax.isListItem(line.text) { skipped.append(line.skipped("Roadmap", .shape)) }
                    afterStep = false
                }
                index += 1
                continue
            }
            var noteLines: [String] = []
            var link: URL?
            index += 1
            while index < section.body.upperBound, CardSyntax.isIndented(lines[index]) {
                let text = lines[index].trimmingCharacters(in: .whitespaces)
                if CardSyntax.isURL(text), link == nil, let url = URL(string: text) {
                    link = url
                } else {
                    noteLines.append(text)
                }
                index += 1
            }
            afterStep = true
            result.append(Step(
                title: head.title, owner: head.owner, done: head.done, pinned: head.pinned,
                note: noteLines.isEmpty ? nil : noteLines.joined(separator: "\n"), link: link
            ))
        }
        return result
    }

    private static func log(in lines: TextLines, _ skipped: inout [SkippedLine]) -> [LogLine] {
        var result: [LogLine] = []
        for line in sectionLines(in: lines, "Log") {
            let text = bullet(line.text)
            let day = String((text ?? line.text).prefix { $0 != " " })
            if let log = text.flatMap(logLine) {
                result.append(log)
                if !CardSyntax.isCalendarDay(day) { skipped.append(line.skipped("Log", .noSuchDay)) }
            } else if CardSyntax.isListItem(line.text) || CardSyntax.date(day) != nil {
                let undated = text != nil && !line.text.contains(#/\d{4}-\d\d-\d\d/#) && day.first?.isNumber != true
                skipped.append(line.skipped("Log", undated ? .logDate : .shape))
            }
        }
        return result
    }

    private static func logLine(_ bullet: String) -> LogLine? {
        let parts = bullet.split(separator: " ", maxSplits: 1)
        guard parts.count == 2, let date = CardSyntax.date(String(parts[0])) else { return nil }
        return LogLine(date: date, text: String(parts[1]))
    }

    private static func links(in lines: TextLines, _ skipped: inout [SkippedLine]) -> [CardLink] {
        var result: [CardLink] = []
        for line in sectionLines(in: lines, "Links") {
            if let link = CardSyntax.link(line.text) {
                result.append(link)
            } else if CardSyntax.isListItem(line.text) || CardSyntax.link("- " + line.text) != nil {
                skipped.append(line.skipped("Links", .shape))
            }
        }
        return result
    }

    private static func accounts(in lines: TextLines, _ skipped: inout [SkippedLine]) -> [AccountLine] {
        var result: [AccountLine] = []
        for line in sectionLines(in: lines, "Accounts") {
            if let account = bullet(line.text).flatMap(account) {
                result.append(account)
            } else if CardSyntax.isListItem(line.text) {
                skipped.append(line.skipped("Accounts", .shape))
            }
        }
        return result
    }

    private static func account(_ bullet: String) -> AccountLine? {
        guard let colon = bullet.firstIndex(of: ":") else { return nil }
        return AccountLine(
            kind: bullet[..<colon].trimmingCharacters(in: .whitespaces),
            value: bullet[bullet.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        )
    }

    private static func services(in lines: TextLines, _ skipped: inout [SkippedLine]) -> [ServiceLine] {
        var result: [ServiceLine] = []
        for line in sectionLines(in: lines, "Services") {
            if let service = CardSyntax.service(line.text) {
                result.append(service)
                if let reason = CardSyntax.serviceProblem(service) { skipped.append(line.skipped("Services", reason)) }
            } else if CardSyntax.isListItem(line.text) {
                skipped.append(line.skipped("Services", .shape))
            }
        }
        return result
    }
}
