import Foundation
import SwiftUI

/// A step's description as written under it on the card: plain lines as text, `- [ ] x` / `- [x] x`
/// as small sub-steps with a box, `- x` as bullets. Links in any line open on click.
struct StepNote: View {
    let note: String
    /// Lines shown before "+N more".
    var maxLines = 6
    var size: CGFloat = 13

    private enum Line {
        case text(String)
        case bullet(String)
        case sub(String, done: Bool)
    }

    var body: some View {
        let lines = StepNote.lines(note)
        VStack(alignment: .leading, spacing: size * 0.3) {
            ForEach(Array(lines.prefix(maxLines).enumerated()), id: \.offset) { _, line in
                row(line)
            }
            if lines.count > maxLines {
                Text("+\(lines.count - maxLines) more").font(Theme.plain(size - 2)).foregroundStyle(Theme.faint)
            }
        }
        .environment(\.openURL, SafeLink.openAction)
    }

    /// The line with `[title](url)` links and bare addresses made clickable; a bare address shows without its scheme.
    static func linked(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        var result = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        // The markdown parser links bare addresses itself; show those shorter.
        for run in result.runs.reversed() {
            guard let url = run.link, String(result[run.range].characters) == url.absoluteString else { continue }
            var short = AttributedString(StepNote.shortAddress(url))
            short.link = url
            result.replaceSubrange(run.range, with: short)
        }
        let plain = String(result.characters)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return result }
        let matches = detector.matches(in: plain, range: NSRange(plain.startIndex..., in: plain))
        for match in matches.reversed() {
            guard let url = match.url, SafeLink.isAllowed(url), let range = Range(match.range, in: plain) else { continue }
            let start = result.characters.index(result.startIndex, offsetBy: plain.distance(from: plain.startIndex, to: range.lowerBound))
            let end = result.characters.index(start, offsetBy: plain.distance(from: range.lowerBound, to: range.upperBound))
            guard result[start..<end].link == nil else { continue }
            var short = AttributedString(StepNote.shortAddress(url))
            short.link = url
            result.replaceSubrange(start..<end, with: short)
        }
        return result
    }

    /// The address without its scheme, cut in the middle past 44 characters.
    private static func shortAddress(_ url: URL) -> String {
        let text = SafeLink.address(url)
        guard text.count > 44 else { return text }
        return String(text.prefix(28)) + "…" + String(text.suffix(15))
    }

    @ViewBuilder
    private func row(_ line: Line) -> some View {
        switch line {
        case .text(let text):
            Text(StepNote.linked(text)).font(Theme.plain(size)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("•").foregroundStyle(Theme.faint)
                Text(StepNote.linked(text)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
            }
            .font(Theme.plain(size))
        case .sub(let text, let done):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: done ? "checkmark.square.fill" : "square")
                    .font(Theme.plain(size - 2))
                    .foregroundStyle(done ? Theme.sub : Theme.faint)
                Text(StepNote.linked(text))
                    .foregroundStyle(done ? Theme.faint : Theme.sub)
                    .strikethrough(done, color: Theme.faint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(Theme.plain(size))
        }
    }

    private static func lines(_ note: String) -> [Line] {
        note.components(separatedBy: "\n").compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { return nil }
            for (prefix, done) in [("- [ ] ", false), ("- [x] ", true), ("- [X] ", true), ("* [ ] ", false), ("* [x] ", true)]
                where line.hasPrefix(prefix) {
                return .sub(String(line.dropFirst(prefix.count)), done: done)
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") { return .bullet(String(line.dropFirst(2))) }
            return .text(line)
        }
    }
}
