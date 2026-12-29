import Foundation

/// Applies one `CardEdit` to a card's text. Line-based: only the lines the edit owns change;
/// every other byte (line endings, trailing newline, unknown sections) stays as it was.
/// An edit whose step, link or service isn't found, or that would add a second open step
/// with the same title, returns the text unchanged.
/// Steps are looked up among open steps first, then done ones.
public enum CardWriter {
    static let sectionOrder = ["Roadmap", "Log", "Links", "Accounts", "Services", "Notes"]
    static let indent = "  "

    public static func apply(_ edit: CardEdit, to text: String) -> String {
        var lines = TextLines(text)
        switch edit {
        case .toggleStep(let title): toggleStep(title, in: &lines)
        case .addStep(let title, let owner): addStep(title, owner: owner, in: &lines)
        case .dropStep(let title):
            if let block = stepBlock(title, in: lines) { lines.remove(block.range) }
        case .replaceStep(let drop, let add, let owner): replaceStep(drop: drop, add: add, owner: owner, in: &lines)
        case .reopenStep(let drop, let reopen): reopenStep(drop: drop, reopen: reopen, in: &lines)
        case .mergeStep(let newTitle, let into): mergeStep(newTitle, into: into, in: &lines)
        case .moveStep(let title, let index): moveStep(title, toOpenIndex: index, in: &lines)
        case .setStepOwner(let title, let owner):
            if let block = stepBlock(title, in: lines) {
                var head = block.head
                head.owner = owner
                lines[block.range.lowerBound] = head.line
            }
        case .setStepNote(let title, let note): setStepNote(title, note, in: &lines)
        case .setStepLink(let title, let url): setStepLink(title, url, in: &lines)
        case .addLink(let link, let drop): addLink(link, drop: drop, in: &lines)
        case .setPinned(let url, let pinned): setPinned(url, pinned, in: &lines)
        case .replacePins(let drop, let pin): replacePins(drop, with: pin, in: &lines)
        case .setLinkOrder(let order): setLinkOrder(order, in: &lines)
        case .changePrice(let service, let price, let from):
            editService(service, in: &lines) { changePrice($0, to: price, from: from) }
        case .setStart(let service, let month):
            editService(service, in: &lines) { var line = $0; line.start = month; return line }
        case .stopService(let service, let month):
            editService(service, in: &lines) { var line = $0; line.stopped = month; return line }
        case .addService(let service): append([CardSyntax.serviceLine(service)], toSection: "Services", in: &lines)
        case .setShared(let id, let uses): setShared(id, uses, in: &lines)
        case .setNotes(let notes): setNotes(notes, in: &lines)
        }
        return lines.text
    }

    /// Splits and joins the text with no edit: the path every edit takes, for the round-trip check.
    public static func rewrite(_ text: String) -> String {
        TextLines(text).text
    }

    // MARK: Steps

    struct StepBlock {
        /// The step line and its indented note and link lines.
        let range: Range<Int>
        let head: CardSyntax.StepHead
    }

    static func stepBlocks(in lines: TextLines) -> [StepBlock] {
        guard let section = lines.section("Roadmap") else { return [] }
        var blocks: [StepBlock] = []
        var index = section.body.lowerBound
        while index < section.body.upperBound {
            guard let head = CardSyntax.stepHead(lines[index]) else {
                index += 1
                continue
            }
            let start = index
            index += 1
            while index < section.body.upperBound, CardSyntax.isIndented(lines[index]) { index += 1 }
            blocks.append(StepBlock(range: start..<index, head: head))
        }
        return blocks
    }

    static func stepBlock(_ title: String, in lines: TextLines) -> StepBlock? {
        let blocks = stepBlocks(in: lines)
        return blocks.first { !$0.head.done && $0.head.title == title } ?? blocks.first { $0.head.title == title }
    }

    static func hasOpenStep(_ title: String, in lines: TextLines) -> Bool {
        stepBlocks(in: lines).contains { !$0.head.done && $0.head.title == title }
    }

    /// The indent of the block's first note or link line, so new lines match the file's style.
    private static func indent(of block: StepBlock, in lines: TextLines) -> String {
        guard let first = block.range.dropFirst().first else { return indent }
        return String(lines[first].prefix { $0 == " " || $0 == "\t" })
    }

    /// Where a new open step goes: after the last open step, else before the first done one.
    private static func endOfOpenSteps(in lines: inout TextLines) -> Int {
        let blocks = stepBlocks(in: lines)
        if let lastOpen = blocks.last(where: { !$0.head.done }) { return lastOpen.range.upperBound }
        if let firstDone = blocks.first { return firstDone.range.lowerBound }
        let section = ensureSection("Roadmap", in: &lines)
        return lines.appendIndex(in: section.body, heading: section.heading)
    }

    private static func toggleStep(_ title: String, in lines: inout TextLines) {
        guard let block = stepBlock(title, in: lines) else { return }
        let done = !block.head.done
        let line = lines[block.range.lowerBound]
        var texts = block.range.map { lines[$0] }
        texts[0] = (done ? "- [x] " : "- [ ] ") + line.dropFirst(block.head.prefix.count)
        lines.remove(block.range)
        let blocks = stepBlocks(in: lines)
        let target: Int
        if done {
            // A newly done step goes to the top of the done group.
            target = blocks.first(where: \.head.done)?.range.lowerBound ?? endOfOpenSteps(in: &lines)
        } else {
            target = endOfOpenSteps(in: &lines)
        }
        lines.insert(texts, at: target)
    }

    private static func addStep(_ title: String, owner: Owner, in lines: inout TextLines) {
        let title = CardSyntax.oneLine(title)
        guard !title.isEmpty, !hasOpenStep(title, in: lines) else { return }
        let head = CardSyntax.StepHead(prefix: "- [ ] ", done: false, title: title, owner: owner, pinned: false)
        let target = endOfOpenSteps(in: &lines)
        lines.insert([head.line], at: target)
    }

    private static func replaceStep(drop: String, add: String, owner: Owner, in lines: inout TextLines) {
        guard let block = openStepBlock(drop, in: lines) else { return }
        var edited = lines
        edited.remove(block.range)
        let before = edited.text
        addStep(add, owner: owner, in: &edited)
        if edited.text != before { lines = edited }
    }

    private static func reopenStep(drop: String, reopen: String, in lines: inout TextLines) {
        guard let block = openStepBlock(drop, in: lines),
              stepBlocks(in: lines).contains(where: { $0.head.done && $0.head.title == reopen }),
              !hasOpenStep(reopen, in: lines) || reopen == drop else { return }
        var edited = lines
        edited.remove(block.range)
        guard let done = stepBlocks(in: edited).first(where: { $0.head.done && $0.head.title == reopen }) else { return }
        var texts = done.range.map { edited[$0] }
        texts[0] = "- [ ] " + texts[0].dropFirst(done.head.prefix.count)
        edited.remove(done.range)
        edited.insert(texts, at: endOfOpenSteps(in: &edited))
        lines = edited
    }

    private static func openStepBlock(_ title: String, in lines: TextLines) -> StepBlock? {
        stepBlocks(in: lines).first { !$0.head.done && $0.head.title == title }
    }

    private static func mergeStep(_ newTitle: String, into title: String, in lines: inout TextLines) {
        let newTitle = CardSyntax.oneLine(newTitle)
        guard !newTitle.isEmpty, !hasOpenStep(newTitle, in: lines), let block = stepBlock(title, in: lines) else { return }
        // Notes come before the link line.
        let firstURL = block.range.dropFirst().first { CardSyntax.isURL(lines[$0].trimmingCharacters(in: .whitespaces)) }
        lines.insert([indent(of: block, in: lines) + newTitle], at: firstURL ?? block.range.upperBound)
    }

    private static func moveStep(_ title: String, toOpenIndex index: Int, in lines: inout TextLines) {
        guard let block = stepBlock(title, in: lines) else { return }
        var texts = block.range.map { lines[$0] }
        if !block.head.pinned { texts[0] += " " + CardSyntax.pin }
        lines.remove(block.range)
        let open = stepBlocks(in: lines).filter { !$0.head.done }
        let target = index >= 0 && index < open.count ? open[index].range.lowerBound : endOfOpenSteps(in: &lines)
        lines.insert(texts, at: target)
    }

    private static func setStepNote(_ title: String, _ note: String?, in lines: inout TextLines) {
        guard let block = stepBlock(title, in: lines) else { return }
        let lineIndent = indent(of: block, in: lines)
        let noteIndexes = block.range.dropFirst().filter { !CardSyntax.isURL(lines[$0].trimmingCharacters(in: .whitespaces)) }
        for index in noteIndexes.reversed() { lines.remove(index..<(index + 1)) }
        // A note keeps its own lines; "\r\n", "\r" and "\n" all split.
        let newLines = (note ?? "")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { lineIndent + $0 }
        lines.insert(newLines, at: block.range.lowerBound + 1)
    }

    private static func setStepLink(_ title: String, _ url: URL?, in lines: inout TextLines) {
        guard let block = stepBlock(title, in: lines) else { return }
        let urlIndex = block.range.dropFirst().first { CardSyntax.isURL(lines[$0].trimmingCharacters(in: .whitespaces)) }
        let lineIndent = indent(of: block, in: lines)
        switch (urlIndex, url) {
        case (let index?, let url?): lines[index] = lineIndent + url.absoluteString
        case (let index?, nil): lines.remove(index..<(index + 1))
        case (nil, let url?): lines.insert([lineIndent + url.absoluteString], at: block.range.upperBound)
        case (nil, nil): break
        }
    }

    // MARK: Links, services, notes

    private static func addLink(_ link: CardLink, drop: [URL], in lines: inout TextLines) {
        let body = lines.section("Links")?.body ?? 0..<0
        guard !body.contains(where: { CardSyntax.link(lines[$0])?.hasAddress(link.url) ?? false }) else { return }
        for old in drop { setPinned(old, false, in: &lines) }
        append([CardSyntax.linkLine(link)], toSection: "Links", in: &lines)
    }

    private static func setPinned(_ url: URL, _ pinned: Bool, in lines: inout TextLines) {
        guard let section = lines.section("Links"),
              // Two lines can hold one address, so look for the one this changes.
              let index = section.body.first(where: { index in
                  CardSyntax.link(lines[index]).map { $0.url == url && $0.pinned != pinned } ?? false
              }) else { return }
        var text = lines[index]
        if pinned {
            text += " " + CardSyntax.linkPin
        } else if let range = text.range(of: CardSyntax.linkPin, options: .backwards) {
            text = String(text[..<range.lowerBound])
            while text.hasSuffix(" ") { text.removeLast() }
        }
        lines[index] = text
    }

    private static func replacePins(_ drop: [URL], with url: URL, in lines: inout TextLines) {
        var edited = lines
        setPinned(url, true, in: &edited)
        guard edited != lines else { return }
        for old in drop where old != url { setPinned(old, false, in: &edited) }
        lines = edited
    }

    /// Refills the existing link lines in the new order; other lines in the section stay where they are.
    private static func setLinkOrder(_ order: [URL], in lines: inout TextLines) {
        guard let section = lines.section("Links") else { return }
        let slots = section.body.filter { CardSyntax.link(lines[$0]) != nil }
        let current = slots.compactMap { index in CardSyntax.link(lines[index]).map { (text: lines[index], url: $0.url) } }
        var used = Set<Int>()
        var ordered: [String] = []
        for url in order {
            guard let match = current.indices.first(where: { !used.contains($0) && current[$0].url == url }) else { continue }
            used.insert(match)
            ordered.append(current[match].text)
        }
        ordered += current.indices.filter { !used.contains($0) }.map { current[$0].text }
        for (slot, text) in zip(slots, ordered) where lines[slot] != text {
            lines[slot] = text
        }
    }

    /// Rewrites the first service line with this name; a change that leaves the service the same writes nothing.
    private static func editService(_ name: String, in lines: inout TextLines, _ change: (ServiceLine) -> ServiceLine) {
        guard let section = lines.section("Services"),
              let index = section.body.first(where: { CardSyntax.service(lines[$0])?.name == name }),
              let service = CardSyntax.service(lines[index]) else { return }
        let changed = change(service)
        if changed != service { lines[index] = CardSyntax.serviceLine(changed) }
    }

    /// A `from` on or before the current price's own start corrects that price (so a second change
    /// in one month replaces the first). An unknown old price is never kept as history.
    private static func changePrice(_ service: ServiceLine, to price: Price, from: Month) -> ServiceLine {
        var line = service
        line.price = price
        line.hasPricePart = true
        guard let priceStart = service.earlier.last?.until ?? service.start else {
            line.start = from
            return line
        }
        if from > priceStart, service.price != .unknown {
            line.earlier.append(PricePeriod(price: service.price, until: from))
        }
        return line
    }

    /// Matches the old top-level `- ` bullets to the new notes by text. Between two matches, old and
    /// new notes pair up in order (an edited note keeps its indented lines); a leftover old bullet goes
    /// with its indented lines, a leftover new one goes after the bullet before it. Paragraphs,
    /// sub-headings and blank lines stay where they are.
    private static func setNotes(_ notes: [String], in lines: inout TextLines) {
        let notes = notes.map(CardSyntax.oneLine).filter { !$0.isEmpty }
        guard lines.section("Notes") != nil || !notes.isEmpty else { return }
        let section = ensureSection("Notes", in: &lines)
        let blocks = noteBlocks(section.body, in: lines)
        let old = blocks.map { lines[$0.lowerBound].dropFirst(2).trimmingCharacters(in: .whitespaces) }
        var changes: [(at: Int, apply: (inout TextLines) -> Void)] = []
        var oldStart = 0, newStart = 0
        for (oldMatch, newMatch) in matches(old, notes) + [(blocks.count, notes.count)] {
            let paired = min(oldMatch - oldStart, newMatch - newStart)
            for offset in 0..<paired where old[oldStart + offset] != notes[newStart + offset] {
                let index = blocks[oldStart + offset].lowerBound
                let text = "- " + notes[newStart + offset]
                changes.append((index, { $0[index] = text }))
            }
            for block in blocks[(oldStart + paired)..<oldMatch] {
                changes.append((block.lowerBound, { $0.remove(block) }))
            }
            let added = notes[(newStart + paired)..<newMatch].map { "- " + $0 }
            if !added.isEmpty {
                let previous = oldStart + paired - 1
                let at = previous >= 0 ? blocks[previous].upperBound
                    : oldMatch < blocks.count ? blocks[oldMatch].lowerBound
                    : lines.appendIndex(in: section.body, heading: section.heading)
                changes.append((at, { $0.insert(added, at: at) }))
            }
            oldStart = oldMatch + 1
            newStart = newMatch + 1
        }
        // Bottom up, so earlier line numbers stay right.
        for change in changes.sorted(by: { $0.at > $1.at }) { change.apply(&lines) }
    }

    /// Each top-level bullet with the indented lines under it.
    private static func noteBlocks(_ body: Range<Int>, in lines: TextLines) -> [Range<Int>] {
        var blocks: [Range<Int>] = []
        for index in body where lines[index].hasPrefix("- ") {
            var end = index + 1
            while end < body.upperBound, CardSyntax.isIndented(lines[end]) { end += 1 }
            blocks.append(index..<end)
        }
        return blocks
    }

    /// Index pairs of a longest common subsequence of `a` and `b`, in order.
    private static func matches(_ a: [String], _ b: [String]) -> [(Int, Int)] {
        var common = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            for j in stride(from: b.count - 1, through: 0, by: -1) {
                common[i][j] = a[i] == b[j] ? common[i + 1][j + 1] + 1 : max(common[i + 1][j], common[i][j + 1])
            }
        }
        var result: [(Int, Int)] = []
        var i = 0, j = 0
        while i < a.count, j < b.count {
            if a[i] == b[j] {
                result.append((i, j))
                i += 1
                j += 1
            } else if common[i + 1][j] >= common[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }
        return result
    }

    // MARK: Front matter

    /// Rewrites the `shared:` line as an inline list, or adds one before the closing `---`.
    /// A card with no front matter is left alone.
    private static func setShared(_ id: String, _ uses: Bool, in lines: inout TextLines) {
        guard let end = lines.frontmatterEnd else { return }
        let index = (1..<end).first { !CardSyntax.isIndented(lines[$0]) && CardSyntax.keyValue(lines[$0])?.0 == "shared" }
        let current = index.flatMap { CardSyntax.keyValue(lines[$0]) }.map { CardSyntax.inlineList($0.1) } ?? []
        guard current.contains(id) != uses else { return }
        let ids = uses ? current + [id] : current.filter { $0 != id }
        let line = "shared: [" + ids.joined(separator: ", ") + "]"
        if let index {
            lines[index] = line
        } else {
            lines.insert([line], at: end)
        }
    }

    // MARK: Sections

    private static func append(_ texts: [String], toSection name: String, in lines: inout TextLines) {
        let section = ensureSection(name, in: &lines)
        lines.insert(texts, at: lines.appendIndex(in: section.body, heading: section.heading))
    }

    /// Adds a missing section before the first later one in the usual order, or at the end.
    @discardableResult
    private static func ensureSection(_ name: String, in lines: inout TextLines) -> (heading: Int, body: Range<Int>) {
        if let section = lines.section(name) { return section }
        let later = sectionOrder.drop { $0 != name }.dropFirst()
        if let next = later.compactMap({ lines.section($0)?.heading }).min() {
            lines.insert(["## " + name, ""], at: next)
        } else if let last = lines.items.last, !last.text.trimmingCharacters(in: .whitespaces).isEmpty {
            lines.insert(["", "## " + name], at: lines.count)
        } else {
            lines.insert(["## " + name], at: lines.count)
        }
        return lines.section(name) ?? (lines.count - 1, lines.count..<lines.count)
    }
}
