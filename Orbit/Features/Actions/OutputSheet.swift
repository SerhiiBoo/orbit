import OrbitCore
import SwiftUI

/// The full output of the card's last run.
struct OutputSheet: View {
    @Environment(AppModel.self) private var model
    let runner: CommandRunner

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(runner.action?.title ?? "Output").font(Theme.plain(15, .semibold))
                    Text("\(runner.action?.run ?? "") · \(runner.folder ?? "")")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.faint)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Text(status).font(Theme.plain(12, .semibold)).foregroundStyle(Theme.sub)
            }
            ScrollView {
                Text(runner.output.isEmpty ? "No output." : runner.output)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .defaultScrollAnchor(.bottom)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.ink.opacity(0.06)))
            HStack {
                Spacer()
                Button("Close") { model.panel = nil }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 680, height: 460)
        .foregroundStyle(Theme.text)
    }

    private var status: String {
        switch runner.state {
        case .idle: ""
        case .running: "running"
        case .finished(let ok, _): ok ? "finished" : "failed"
        }
    }
}
