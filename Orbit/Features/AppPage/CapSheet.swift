import OrbitCore
import SwiftUI

/// The 9th open step: pick a step to drop, or one to merge the new step into as a note line.
struct CapSheet: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let newTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("8 open steps is the limit").font(Theme.plain(17, .semibold))
            Text(model.capReopens
                 ? "“\(newTitle)” reopens once one step is dropped."
                 : "“\(newTitle)” goes in once one step is dropped, or merge it into a step as a note.")
                .font(Theme.plain(12))
                .foregroundStyle(Theme.sub)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                ForEach(Array(card.openSteps.enumerated()), id: \.offset) { _, step in
                    row(step)
                }
            }
            HStack {
                Spacer()
                Button {
                    model.closeCap()
                } label: {
                    Pill(title: "Cancel")
                }
                .buttonStyle(.pointer)
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 460)
        .foregroundStyle(Theme.text)
    }

    private func row(_ step: Step) -> some View {
        HStack(spacing: 10) {
            Image(systemName: OwnerGlyph.symbol(step.owner)).font(Theme.plain(10)).foregroundStyle(Theme.faint).frame(width: 14)
            Text(step.title).font(Theme.plain(13)).lineLimit(1)
            if step.pinned { PinMark() }
            Spacer(minLength: 8)
            Button("Drop") { Task { await model.resolveCap(card.id, newTitle: newTitle, choice: .drop(step.title)) } }
                .buttonStyle(.pointer)
                .font(Theme.plain(12, .semibold))
                .foregroundStyle(Theme.sub)
            if !model.capReopens {
                Button("Merge into") { Task { await model.resolveCap(card.id, newTitle: newTitle, choice: .merge(into: step.title)) } }
                    .buttonStyle(.pointer)
                    .font(Theme.plain(12, .semibold))
                    .foregroundStyle(Theme.sub)
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hair).frame(height: 1) }
    }
}
