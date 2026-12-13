import OrbitCore
import SwiftUI

/// Takes the place of the action buttons while a command runs (7b), and shows how it ended.
struct RunningView: View {
    let runner: CommandRunner
    let accent: Color
    /// "0.102.1 (233)" from the repo, shown after the action title.
    let version: String?
    let onShowOutput: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            switch runner.state {
            case .idle:
                EmptyView()
            case .running(let lastLine):
                running(lastLine)
            case .finished(let ok, let tail):
                finished(ok: ok, tail: tail)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.ink.opacity(0.06)))
    }

    private var title: String {
        let name = runner.action?.title ?? "Command"
        return version.map { "\(name) · \($0)" } ?? name
    }

    private var symbol: String {
        runner.action.map(ActionButtonRow.symbol) ?? "play.fill"
    }

    @ViewBuilder
    private func running(_ lastLine: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(Theme.plain(11))
            Text(title).font(Theme.plain(12, .semibold)).lineLimit(1)
            Spacer()
            Button("Stop") { runner.stop() }
                .buttonStyle(.pointer)
                .font(Theme.plain(11, .semibold))
                .foregroundStyle(Theme.sub)
                .help("Stop this command")
        }
        SweepBar(accent: accent).frame(height: 4)
        Text(footer(lastLine))
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(Theme.faint)
            .lineLimit(1)
            .truncationMode(.middle)
    }

    @ViewBuilder
    private func finished(ok: Bool, tail: [String]) -> some View {
        HStack(spacing: 8) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(Theme.plain(11))
                .foregroundStyle(ok ? accent : Theme.amber)
            Text(ok ? "\(title) finished" : "\(title) failed").font(Theme.plain(12, .semibold)).lineLimit(1)
            Spacer()
            Button("Show output", action: onShowOutput)
                .buttonStyle(.pointer)
                .font(Theme.plain(11, .semibold))
                .foregroundStyle(Theme.sub)
            Button("Done") { runner.reset() }
                .buttonStyle(.pointer)
                .font(Theme.plain(11, .semibold))
                .foregroundStyle(Theme.sub)
        }
        // A failure shows its last lines; a success needs none.
        if !ok {
            ForEach(Array(tail.suffix(3).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.sub)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    /// "Archiving · pets testflight": the newest output line, then the command.
    private func footer(_ lastLine: String) -> String {
        let command = runner.action?.run ?? ""
        return lastLine.isEmpty ? command : "\(lastLine) · \(command)"
    }
}

/// Commands report no progress, so the bar shows a segment sweeping across instead.
private struct SweepBar: View {
    let accent: Color
    static let period: TimeInterval = 1.6
    static let segment: CGFloat = 0.35

    var body: some View {
        TimelineView(.animation) { context in
            GeometryReader { geometry in
                let phase = context.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: SweepBar.period) / SweepBar.period
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.ink.opacity(0.08))
                    Capsule().fill(accent)
                        .frame(width: width * SweepBar.segment)
                        .offset(x: (width * (1 + SweepBar.segment)) * phase - width * SweepBar.segment)
                }
                .clipShape(Capsule())
            }
        }
    }
}
