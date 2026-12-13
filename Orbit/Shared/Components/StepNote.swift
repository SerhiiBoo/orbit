import SwiftUI

/// A step's description as written under it on the card: plain lines as text, `- [ ] x` / `- [x] x`
/// as small sub-steps with a box, `- x` as bullets.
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
    }

    @ViewBuilder
    private func row(_ line: Line) -> some View {
        switch line {
        case .text(let text):
            Text(text).font(Theme.plain(size)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("•").foregroundStyle(Theme.faint)
                Text(text).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
            }
            .font(Theme.plain(size))
        case .sub(let text, let done):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: done ? "checkmark.square.fill" : "square")
                    .font(Theme.plain(size - 2))
                    .foregroundStyle(done ? Theme.sub : Theme.faint)
                Text(text)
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
