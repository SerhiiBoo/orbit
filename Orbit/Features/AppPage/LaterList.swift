import OrbitCore
import SwiftUI

/// Open steps 4–12 as a list, "+N more" past the cap, and "Add step".
struct LaterList: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var showAll = false

    var body: some View {
        let open = card.openSteps
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(title: "Later", trailing: "\(min(open.count, Card.maxOpenSteps)) of \(Card.maxOpenSteps)")
                .padding(.top, 24)
            ForEach(Array(open.dropFirst(3).prefix(showAll ? open.count : Card.maxOpenSteps - 3).enumerated()), id: \.offset) { offset, step in
                StepDrag(card: card, step: step) { row(step) }
                    .stepDrop(card: card, toOpenIndex: offset + 3)
                    .staggerIn(offset + 3)
            }
            if open.count > Card.maxOpenSteps {
                Button {
                    withAnimation(Motion.settle) { showAll.toggle() }
                } label: {
                    Text(showAll ? "Show less" : "+\(open.count - Card.maxOpenSteps) more")
                        .font(Theme.plain(12)).foregroundStyle(Theme.faint)
                        .padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 4)
                        .contentShape(Rectangle())
                        .hoverHighlight(cornerRadius: 8)
                }
                .buttonStyle(.pointer)
            }
            AddStepField(card: card)
        }
        .animation(Motion.settle, value: open.map(\.title))
    }

    private func row(_ step: Step) -> some View {
        HStack(spacing: 10) {
            TickCircle(size: 13, lineWidth: 1.5, color: Theme.ink.opacity(0.25)) {
                Task { await model.toggleStep(card.id, title: step.title) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title).font(Theme.plain(13)).foregroundStyle(Theme.sub).lineLimit(1)
                if let note = step.note {
                    StepNote(note: note, maxLines: 1, size: 11)
                        .lineLimit(1)
                        .opacity(0.8)
                }
            }
            if step.pinned { PinMark() }
            if step.link != nil {
                Image(systemName: "link").font(Theme.plain(9)).foregroundStyle(Theme.faint)
            }
            Spacer(minLength: 4)
            Image(systemName: OwnerGlyph.symbol(step.owner)).font(Theme.plain(9)).foregroundStyle(Theme.faint)
        }
        .padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 6)
        .contentShape(Rectangle())
        .hoverHighlight(cornerRadius: 8)
    }
}
