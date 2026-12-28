import OrbitCore
import SwiftUI

/// "2 lines not read" in quiet grey, only when there are some. A click shows the lines and why.
struct SkippedNote: View {
    @Environment(AppModel.self) private var model
    let lines: [SkippedLine]

    var body: some View {
        Button { model.panel = .skipped } label: {
            Text(lines.count == 1 ? "1 line not read" : "\(lines.count) lines not read")
                .font(Theme.plain(12, .medium))
                .foregroundStyle(Theme.faint)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pointer)
        .panelPopover(.skipped) { SkippedPopover(lines: lines) }
        // The note goes away once the lines are fixed; the popover must not come back by itself with the next one.
        .onDisappear {
            if model.panel == .skipped { model.panel = nil }
        }
    }
}

struct SkippedPopover: View {
    let lines: [SkippedLine]
    /// More lines than this scroll.
    private static let fitting = 4
    private static let scrollHeight: CGFloat = 440

    var body: some View {
        PopoverContent(width: 400) {
            VStack(alignment: .leading, spacing: 14) {
                Text("LINES ORBIT COULDN'T READ").font(Theme.plain(11, .bold)).tracking(1.4).foregroundStyle(Theme.sub)
                if lines.count > Self.fitting {
                    ScrollView { rows }.frame(height: Self.scrollHeight)
                } else {
                    rows
                }
            }
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(lines) { line in
                VStack(alignment: .leading, spacing: 6) {
                    Text(SkippedWords.place(line)).font(Theme.plain(12, .semibold)).foregroundStyle(Theme.strong)
                    Text(line.text.trimmingCharacters(in: .whitespaces))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Theme.strong)
                        .lineLimit(4)
                        .textSelection(.enabled)
                        .padding(.horizontal, 10).padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.ink.opacity(0.05)))
                    Text(SkippedWords.reason(line)).font(Theme.plain(12)).foregroundStyle(Theme.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

enum SkippedWords {
    static func place(_ line: SkippedLine) -> String {
        line.place.prefix(1).uppercased() + line.place.dropFirst()
    }

    static func reason(_ line: SkippedLine) -> String {
        switch line.reason {
        case .shape: shape(line.place)
        case .logDate: "No date at the start, so it isn't in the log. Dates look like 2026-12-28."
        case .noSuchDay: "There is no such day, so Orbit shows a different one."
        case .cutOff: "An empty line cuts this off from its step, so the step shows without it."
        case .secondSection: "\(line.place) is in the file twice. Orbit reads only the first one."
        case .price(let text, let losesStart): price(text, losesStart: losesStart)
        case .priceNotLast: "The price has to come last on the line, so it is missing."
        case .month(let text): "\"\(text)\" isn't a month Orbit knows, so it isn't used. Months look like 2026-12."
        case .tooEarly(let text): "\"\(text)\" has to come right before the price, after what the service is for, so it isn't used."
        case .status(let text): "\"\(text)\" isn't a status Orbit knows, so the app shows as active. It can be active or resting."
        case .updated: "Orbit can't read this date, so it is missing. Dates look like 2026-12-28."
        case .nested: nested(line.place)
        case .list: "Orbit reads this as one name. Write several names on one line as [one, two]."
        case .action: "A button needs both an id and a run line, so this one is missing."
        }
    }

    private static func shape(_ place: String) -> String {
        switch place {
        case "Roadmap": "Not written as a step, so it is missing. Steps look like - [ ] Title @you."
        case "Log": "Not written as a log line, so it is missing. They look like - 2026-12-28 What changed."
        case "Links": "Not written as a link, so it is missing. Links look like - [Title](https://example.com)."
        case "Accounts": "Not written as an account, so it is missing. Accounts look like - GitHub: name."
        default: "Not written as a service, so it is missing. Services look like - Name · what it's for · $5/mo."
        }
    }

    private static func price(_ text: String, losesStart: Bool) -> String {
        let isFree = text.lowercased().hasPrefix("free")
        // A long text would only repeat the line above it.
        let subject = text.count <= 20 ? "\"\(text)\"" : "The last part"
        let lost = losesStart ? "the price and the start month are missing" : "the price is missing"
        let example = isFree ? "Free is written $0." : "Prices look like $5/mo or $99/yr."
        return "\(subject) isn't a price Orbit knows, so \(lost). \(example)"
    }

    private static func nested(_ key: String) -> String {
        key == "actions"
            ? "Buttons from here on are missing. Their lines need spaces in front and no empty lines between them."
            : "Orbit reads only the line with \"\(key):\", so what's under it is missing."
    }
}
