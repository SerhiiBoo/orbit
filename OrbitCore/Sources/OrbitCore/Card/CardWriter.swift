import Foundation

/// Applies one `CardEdit` to a card's text. Line-based: only the lines the edit owns change;
/// every other byte (line endings, trailing newline, unknown sections) stays as it was.
/// An edit whose step, link or service isn't found returns the text unchanged.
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
        case .addLink(let link): append([CardSyntax.linkLine(link)], toSection: "Links", in: &lines)
        case .setPinned(let url, let pinned): setPinned(url, pinned, in: &lines)
        case .setPrice(let service, let price): setPrice(service, price, in: &lines)
        case .addService(let service): append([CardSyntax.serviceLine(service)], toSection: "Services", in: &lines)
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
        stepBlocks(in: lines).first { $0.head.title == title }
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
        let head = CardSyntax.StepHead(prefix: "- [ ] ", done: false, title: title, owner: owner, pinned: false)
        let target = endOfOpenSteps(in: &lines)
        lines.insert([head.line], at: target)
    }

    private static func mergeStep(_ newTitle: String, into title: String, in lines: inout TextLines) {
        guard let block = stepBlock(title, in: lines) else { return }
        // Notes come before the link line.
        let firstURL = block.range.dropFirst().first { CardSyntax.isURL(lines[$0].trimmingCharacters(in: .whitespaces)) }
        lines.insert([indent + newTitle], at: firstURL ?? block.range.upperBound)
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
        let noteIndexes = block.range.dropFirst().filter { !CardSyntax.isURL(lines[$0].trimmingCharacters(in: .whitespaces)) }
        for index in noteIndexes.reversed() { lines.remove(index..<(index + 1)) }
        let newLines = (note ?? "")
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { indent + $0 }
        lines.insert(newLines, at: block.range.lowerBound + 1)
    }

    private static func setStepLink(_ title: String, _ url: URL?, in lines: inout TextLines) {
        guard let block = stepBlock(title, in: lines) else { return }
        let urlIndex = block.range.dropFirst().first { CardSyntax.isURL(lines[$0].trimmingCharacters(in: .whitespaces)) }
        switch (urlIndex, url) {
        case (let index?, let url?): lines[index] = indent + url.absoluteString
        case (let index?, nil): lines.remove(index..<(index + 1))
        case (nil, let url?): lines.insert([indent + url.absoluteString], at: block.range.upperBound)
        case (nil, nil): break
        }
    }

    // MARK: Links, services, notes

    private static func setPinned(_ url: URL, _ pinned: Bool, in lines: inout TextLines) {
        guard let section = lines.section("Links"),
              let index = section.body.first(where: { CardSyntax.link(lines[$0])?.url == url }),
              let link = CardSyntax.link(lines[index]), link.pinned != pinned else { return }
        var text = lines[index]
        if pinned {
            text += " " + CardSyntax.linkPin
        } else if let range = text.range(of: CardSyntax.linkPin, options: .backwards) {
            text = String(text[..<range.lowerBound])
            while text.hasSuffix(" ") { text.removeLast() }
        }
        lines[index] = text
    }

    private static func setPrice(_ service: String, _ price: Price, in lines: inout TextLines) {
        guard let section = lines.section("Services"),
              let index = section.body.first(where: { CardSyntax.service(lines[$0])?.name == service }) else { return }
        let text = lines[index]
        if let range = text.range(of: CardSyntax.separator, options: .backwards) {
            lines[index] = String(text[..<range.upperBound]) + price.text
        } else {
            lines[index] = text + CardSyntax.separator + price.text
        }
    }

    private static func setNotes(_ notes: [String], in lines: inout TextLines) {
        let section = ensureSection("Notes", in: &lines)
        let filled = section.body.filter { !lines[$0].trimmingCharacters(in: .whitespaces).isEmpty }
        let start = filled.first ?? section.heading + 1
        if let first = filled.first, let last = filled.last {
            lines.remove(first..<(last + 1))
        }
        lines.insert(notes.map { "- " + $0 }, at: start)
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
