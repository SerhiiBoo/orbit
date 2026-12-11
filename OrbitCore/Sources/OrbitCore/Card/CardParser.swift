import Foundation

/// Reads a card file. Never throws: text it doesn't understand is skipped, missing fields stay empty.
public enum CardParser {
    public static func parse(_ text: String, id: String) -> Card {
        let lines = TextLines(text)
        var card = Card(id: id)
        if let end = lines.frontmatterEnd {
            applyFrontmatter((1..<end).map { lines[$0] }, to: &card)
        }
        card.steps = steps(in: lines)
        card.log = bullets(in: lines, section: "Log").compactMap(logLine)
        card.links = sectionLines(in: lines, "Links").compactMap(CardSyntax.link)
        card.accounts = bullets(in: lines, section: "Accounts").compactMap(account)
        card.services = sectionLines(in: lines, "Services").compactMap(CardSyntax.service)
        card.notes = bullets(in: lines, section: "Notes")
        return card
    }

    // MARK: Frontmatter

    /// A small YAML subset: `key: value`, inline `[a, b]` lists, and the `actions:` list of maps.
    private static func applyFrontmatter(_ lines: [String], to card: inout Card) {
        var index = 0
        while index < lines.count {
            let line = lines[index]
            index += 1
            guard !CardSyntax.isIndented(line), let (key, value) = keyValue(line) else { continue }
            switch key {
            case "name": card.name = value
            case "status": card.status = CardStatus(rawValue: value.lowercased()) ?? .active
            case "accent": card.accent = value
            case "repo": card.repo = value.isEmpty ? nil : value
            case "note": card.note = value.isEmpty ? nil : value
            case "updated": card.updated = CardSyntax.date(value)
            case "state": card.state = value
            case "shared": card.shared = list(value)
            case "devices": card.devices = list(value)
            case "actions":
                var block: [String] = []
                while index < lines.count, CardSyntax.isIndented(lines[index]) {
                    block.append(lines[index])
                    index += 1
                }
                card.actions = actions(block)
            default: break
            }
        }
    }

    private static func keyValue(_ line: String) -> (String, String)? {
        guard let colon = line.firstIndex(of: ":") else { return nil }
        let key = line[..<colon].trimmingCharacters(in: .whitespaces)
        var value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        // A comment after a value, as in the spec's example (`status: active   # active | resting`).
        if !value.hasPrefix("\""), !value.hasPrefix("'"), let hash = value.range(of: " #") {
            value = value[..<hash.lowerBound].trimmingCharacters(in: .whitespaces)
        }
        return (key, unquote(value))
    }

    private static func unquote(_ value: String) -> String {
        for quote in ["\"", "'"] where value.count >= 2 && value.hasPrefix(quote) && value.hasSuffix(quote) {
            return String(value.dropFirst().dropLast())
        }
        return value
    }

    private static func list(_ value: String) -> [String] {
        guard value.hasPrefix("["), value.hasSuffix("]") else { return value.isEmpty ? [] : [value] }
        return value.dropFirst().dropLast()
            .split(separator: ",")
            .map { unquote($0.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.isEmpty }
    }

    private static func actions(_ block: [String]) -> [CardAction] {
        var result: [CardAction] = []
        var current: [String: String] = [:]
        func flush() {
            if let id = current["id"], let run = current["run"] {
                result.append(CardAction(id: id, title: current["title"] ?? id, run: run))
            }
            current = [:]
        }
        for line in block {
            var trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("- ") {
                flush()
                trimmed = String(trimmed.dropFirst(2))
            }
            guard let colon = trimmed.firstIndex(of: ":") else { continue }
            let key = trimmed[..<colon].trimmingCharacters(in: .whitespaces)
            let value = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            current[key] = unquote(value)
        }
        flush()
        return result
    }

    // MARK: Sections

    private static func sectionLines(in lines: TextLines, _ name: String) -> [String] {
        guard let section = lines.section(name) else { return [] }
        return section.body.map { lines[$0] }
    }

    /// Top-level `- ` bullets of a section, without the dash.
    private static func bullets(in lines: TextLines, section name: String) -> [String] {
        sectionLines(in: lines, name)
            .filter { $0.hasPrefix("- ") }
            .map { $0.dropFirst(2).trimmingCharacters(in: .whitespaces) }
    }

    private static func steps(in lines: TextLines) -> [Step] {
        guard let section = lines.section("Roadmap") else { return [] }
        var result: [Step] = []
        var index = section.body.lowerBound
        while index < section.body.upperBound {
            guard let head = CardSyntax.stepHead(lines[index]) else {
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
            result.append(Step(
                title: head.title, owner: head.owner, done: head.done, pinned: head.pinned,
                note: noteLines.isEmpty ? nil : noteLines.joined(separator: "\n"), link: link
            ))
        }
        return result
    }

    private static func logLine(_ bullet: String) -> LogLine? {
        let parts = bullet.split(separator: " ", maxSplits: 1)
        guard parts.count == 2, let date = CardSyntax.date(String(parts[0])) else { return nil }
        return LogLine(date: date, text: String(parts[1]))
    }

    private static func account(_ bullet: String) -> AccountLine? {
        guard let colon = bullet.firstIndex(of: ":") else { return nil }
        return AccountLine(
            kind: bullet[..<colon].trimmingCharacters(in: .whitespaces),
            value: bullet[bullet.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        )
    }
}
