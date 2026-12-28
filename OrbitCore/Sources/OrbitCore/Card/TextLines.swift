import Foundation

/// A card file as lines, each with its own line ending, so a write can change a few lines
/// and give back every other byte as it was (CRLF, no trailing newline).
struct TextLines: Equatable {
    struct Line: Equatable {
        var text: String
        /// "\n", "\r\n", or "" for a last line without a newline.
        var end: String
    }

    var items: [Line]
    /// Ending for new lines: the file's own first ending.
    let eol: String

    init(_ text: String) {
        // NSString splitting works on UTF-16, so "\r\n" splits at "\n" and leaves "\r" behind.
        let parts = text.components(separatedBy: "\n")
        var items: [Line] = []
        for (index, part) in parts.enumerated() {
            let isLast = index == parts.count - 1
            if isLast {
                if !part.isEmpty { items.append(Line(text: part, end: "")) }
            } else if part.hasSuffix("\r") {
                items.append(Line(text: String(part.dropLast()), end: "\r\n"))
            } else {
                items.append(Line(text: part, end: "\n"))
            }
        }
        self.items = items
        self.eol = items.first { !$0.end.isEmpty }?.end ?? "\n"
    }

    var text: String {
        items.map { $0.text + $0.end }.joined()
    }

    var count: Int { items.count }

    subscript(index: Int) -> String {
        get { items[index].text }
        set { items[index].text = newValue }
    }

    mutating func insert(_ texts: [String], at index: Int) {
        guard !texts.isEmpty else { return }
        var new = texts.map { Line(text: $0, end: eol) }
        // Adding after a last line with no newline: that line gets one, the new last line doesn't.
        if index == items.count, index > 0, items[index - 1].end.isEmpty {
            items[index - 1].end = eol
            new[new.count - 1].end = ""
        }
        items.insert(contentsOf: new, at: index)
    }

    mutating func remove(_ range: Range<Int>) {
        guard !range.isEmpty else { return }
        let removedLastEnd = range.upperBound == items.count ? items[range.upperBound - 1].end : nil
        items.removeSubrange(range)
        if let removedLastEnd, !items.isEmpty {
            items[items.count - 1].end = removedLastEnd
        }
    }

    // MARK: Structure

    /// Index of the closing `---` of the frontmatter, if the file starts with one.
    var frontmatterEnd: Int? {
        guard count > 0, items[0].text.trimmingCharacters(in: .whitespaces) == "---" else { return nil }
        return (1..<count).first { items[$0].text.trimmingCharacters(in: .whitespaces) == "---" }
    }

    /// The heading line and body range of a `## <name>` section.
    func section(_ name: String) -> (heading: Int, body: Range<Int>)? {
        let start = (frontmatterEnd ?? -1) + 1
        guard start < count, let heading = (start..<count).first(where: { CardSyntax.heading(items[$0].text) == name }) else {
            return nil
        }
        let end = ((heading + 1)..<count).first { CardSyntax.heading(items[$0].text) != nil } ?? count
        return (heading, (heading + 1)..<end)
    }

    /// Where to append a line to a section: after its last non-blank line.
    func appendIndex(in body: Range<Int>, heading: Int) -> Int {
        let last = body.last { !items[$0].text.trimmingCharacters(in: .whitespaces).isEmpty }
        return (last ?? heading) + 1
    }
}

/// Small helpers for the card's markdown lines, shared by the parser and the writer.
enum CardSyntax {
    static let pin = "📌"
    static let linkPin = "#pin"
    static let separator = " · "

    static func heading(_ line: String) -> String? {
        guard line.hasPrefix("## ") else { return nil }
        return line.dropFirst(3).trimmingCharacters(in: .whitespaces)
    }

    static func isIndented(_ line: String) -> Bool {
        guard let first = line.first else { return false }
        return (first == " " || first == "\t") && !line.trimmingCharacters(in: .whitespaces).isEmpty
    }

    static func isURL(_ text: String) -> Bool {
        text.hasPrefix("https://") || text.hasPrefix("http://")
    }

    /// `- [ ] title @you 📌` → its parts. The checkbox prefix is kept so a rewrite keeps `[X]`.
    struct StepHead {
        var prefix: String
        var done: Bool
        var title: String
        var owner: Owner
        var pinned: Bool

        var line: String {
            prefix + title + " @" + owner.rawValue + (pinned ? " " + CardSyntax.pin : "")
        }
    }

    static func stepHead(_ line: String) -> StepHead? {
        let prefixes = [("- [ ] ", false), ("- [x] ", true), ("- [X] ", true)]
        guard let (prefix, done) = prefixes.first(where: { line.hasPrefix($0.0) }) else { return nil }
        var rest = String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
        var owner: Owner?
        var pinned = false
        var changed = true
        while changed {
            changed = false
            rest = dropPinSelector(rest)
            if rest.hasSuffix(pin) {
                pinned = true
                rest = String(rest.dropLast(pin.count)).trimmingCharacters(in: .whitespaces)
                changed = true
            }
            for candidate in [Owner.you, .agents] where owner == nil && rest.hasSuffix("@" + candidate.rawValue) {
                owner = candidate
                rest = String(rest.dropLast(candidate.rawValue.count + 1)).trimmingCharacters(in: .whitespaces)
                changed = true
            }
        }
        return StepHead(prefix: prefix, done: done, title: rest, owner: owner ?? .agents, pinned: pinned)
    }

    /// `📌` + U+FE0F (emoji style) → `📌`, so the pin is still found. Other emoji keep their selector.
    static func dropPinSelector(_ text: String) -> String {
        let scalars = text.unicodeScalars
        guard scalars.last == "\u{FE0F}", scalars.dropLast().last == "📌" else { return text }
        return String(Substring(scalars.dropLast()))
    }

    /// A title, note or link title on one line: line breaks become spaces.
    static func oneLine(_ text: String) -> String {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// A front matter `key: value` line, value unquoted and without a trailing ` # comment`.
    static func keyValue(_ line: String) -> (String, String)? {
        guard let colon = line.firstIndex(of: ":") else { return nil }
        let key = line[..<colon].trimmingCharacters(in: .whitespaces)
        var value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        // A comment after a value, as in the spec's example (`status: active   # active | resting`).
        if !value.hasPrefix("\""), !value.hasPrefix("'"), let hash = value.range(of: " #") {
            value = value[..<hash.lowerBound].trimmingCharacters(in: .whitespaces)
        }
        return (key, unquote(value))
    }

    static func unquote(_ value: String) -> String {
        for quote in ["\"", "'"] where value.count >= 2 && value.hasPrefix(quote) && value.hasSuffix(quote) {
            return String(value.dropFirst().dropLast())
        }
        return value
    }

    /// `[a, b]` → its items; a bare value is a list of one.
    static func inlineList(_ value: String) -> [String] {
        guard value.hasPrefix("["), value.hasSuffix("]") else { return value.isEmpty ? [] : [value] }
        return value.dropFirst().dropLast()
            .split(separator: ",")
            .map { unquote($0.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.isEmpty }
    }

    /// `- [title](url) #pin` or a bare `- https://…` line.
    static func link(_ line: String) -> CardLink? {
        guard line.hasPrefix("- ") else { return nil }
        var rest = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
        var pinned = false
        if rest.hasSuffix(linkPin) {
            pinned = true
            rest = String(rest.dropLast(linkPin.count)).trimmingCharacters(in: .whitespaces)
        }
        if isURL(rest), let url = URL(string: rest) {
            return CardLink(title: url.host() ?? rest, url: url, pinned: pinned)
        }
        guard rest.hasPrefix("["), rest.hasSuffix(")"), let (title, close) = linkTitle(rest) else { return nil }
        let urlStart = rest.index(close, offsetBy: 2)
        let urlEnd = rest.index(before: rest.endIndex)
        guard urlStart <= urlEnd, let url = URL(string: String(rest[urlStart..<urlEnd])) else { return nil }
        return CardLink(title: title, url: url, pinned: pinned)
    }

    /// The title of `[title](url)` with `\[` and `\]` unescaped, and the index of the first unescaped `](`.
    private static func linkTitle(_ text: String) -> (String, String.Index)? {
        var title = ""
        var index = text.index(after: text.startIndex)
        while index < text.endIndex {
            let character = text[index]
            let next = text.index(after: index)
            if character == "\\", next < text.endIndex, text[next] == "[" || text[next] == "]" {
                title.append(text[next])
                index = text.index(after: next)
                continue
            }
            if character == "]", next < text.endIndex, text[next] == "(" { return (title, index) }
            title.append(character)
            index = next
        }
        return nil
    }

    static func linkLine(_ link: CardLink) -> String {
        let title = oneLine(link.title)
            .replacingOccurrences(of: "[", with: "\\[")
            .replacingOccurrences(of: "]", with: "\\]")
        return "- [\(title)](\(link.url.absoluteString))" + (link.pinned ? " " + linkPin : "")
    }

    /// `- Name · purpose · from 2025-10 · $0 to 2026-05 · stopped 2026-08 · $25/mo`, or in shared.md
    /// ``- `id` Name · …``. History parts and the price part are optional.
    static func service(_ line: String) -> ServiceLine? {
        guard line.hasPrefix("- ") else { return nil }
        var rest = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
        var sharedID: String?
        if rest.hasPrefix("`"), let close = rest.dropFirst().firstIndex(of: "`") {
            sharedID = String(rest[rest.index(after: rest.startIndex)..<close])
            rest = rest[rest.index(after: close)...].trimmingCharacters(in: .whitespaces)
        }
        var parts = rest.components(separatedBy: separator).map { $0.trimmingCharacters(in: .whitespaces) }
        guard let name = parts.first, !name.isEmpty else { return nil }
        parts.removeFirst()
        // `- Resend · sign-in emails` has no price part: the last part is the purpose.
        let hasPrice = parts.count > 0 && isPriceText(parts[parts.count - 1])
        let price = hasPrice ? Price(text: parts.removeLast()) : .unknown
        var service = ServiceLine(sharedID: sharedID, name: name, purpose: "", price: price, hasPricePart: hasPrice)
        // Walk back from the end; the first part that isn't history ends it, the rest is the purpose.
        var earlier: [PricePeriod] = []
        while let last = parts.last, let part = historyPart(last) {
            switch part {
            case .start(let month): service.start = month
            case .stopped(let month): service.stopped = month
            case .earlier(let period): earlier.insert(period, at: 0)
            case .splitByWork: service.splitByWork = true
            }
            parts.removeLast()
        }
        service.earlier = earlier
        service.purpose = parts.joined(separator: separator)
        return service
    }

    private enum HistoryPart {
        case start(Month), stopped(Month), earlier(PricePeriod), splitByWork
    }

    /// Written before the history parts: older builds stop reading history at a part they don't know,
    /// so there it only joins the purpose.
    static let splitByWorkPart = "split by work"

    /// A whole part that reads exactly `from YYYY-MM`, `stopped YYYY-MM`, `<price> to YYYY-MM` or `split by work`.
    private static func historyPart(_ part: String) -> HistoryPart? {
        if part == splitByWorkPart { return .splitByWork }
        if part.hasPrefix("from "), let month = Month(text: String(part.dropFirst(5))) { return .start(month) }
        if part.hasPrefix("stopped "), let month = Month(text: String(part.dropFirst(8))) { return .stopped(month) }
        guard let range = part.range(of: " to ", options: .backwards),
              let month = Month(text: String(part[range.upperBound...])) else { return nil }
        let priceText = String(part[..<range.lowerBound])
        guard isPriceText(priceText) else { return nil }
        return .earlier(PricePeriod(price: Price(text: priceText), until: month))
    }

    static func isHistoryPart(_ part: String) -> Bool { historyPart(part) != nil }

    /// A service line's price part: a price Orbit reads, or `?`.
    static func isPriceText(_ text: String) -> Bool {
        Price(text: text) != .unknown || text.trimmingCharacters(in: .whitespaces) == "?"
    }

    static func serviceLine(_ service: ServiceLine) -> String {
        let id = service.sharedID.map { "`\($0)` " } ?? ""
        let history = [service.splitByWork ? splitByWorkPart : nil, service.start.map { "from \($0.text)" }]
            + service.earlier.map { "\($0.price.text) to \($0.until.text)" }
            + [service.stopped.map { "stopped \($0.text)" }]
        let parts = [oneLine(service.name), oneLine(service.purpose)]
            + history.compactMap { $0 }
            + (service.hasPricePart || service.price != .unknown ? [service.price.text] : [])
        return "- " + id + parts.filter { !$0.isEmpty }.joined(separator: separator)
    }

    /// `yyyy-MM-dd` as the start of that day in the current time zone.
    static func date(_ text: String) -> Date? {
        let parts = text.split(separator: "-")
        guard parts.count == 3, parts[0].count == 4,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        return Calendar.current.date(from: DateComponents(year: year, month: month, day: day))
    }
}
