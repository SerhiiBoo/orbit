import OrbitCore
import SwiftUI

/// Open steps 2 and 3 as slim cards.
struct NextList: View {
    @Environment(AppModel.self) private var model
    let card: Card

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(title: "Next")
            ForEach(Array(card.openSteps.dropFirst().prefix(2).enumerated()), id: \.offset) { offset, step in
                StepDrag(card: card, step: step) { row(step) }
                    .stepDrop(card: card, toOpenIndex: offset + 1)
                    .staggerIn(offset + 1)
            }
        }
        .animation(Motion.settle, value: card.openSteps.map(\.title))
    }

    private func row(_ step: Step) -> some View {
        HStack(alignment: .center, spacing: 12) {
            TickCircle(size: 18) { Task { await model.toggleStep(card.id, title: step.title) } }
            VStack(alignment: .leading, spacing: 3) {
                Text(step.title).font(Theme.plain(14, .medium)).lineLimit(1)
                if let note = step.note {
                    StepNote(note: note, maxLines: 2, size: 12)
                        .padding(.vertical, 2)
                }
                HStack(spacing: 6) {
                    OwnerGlyph(owner: step.owner, size: 10)
                    if step.pinned { PinMark() }
                    if step.link != nil {
                        Image(systemName: "link").font(Theme.plain(9)).foregroundStyle(Theme.faint)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 17)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.ink.opacity(isOpen(step) ? 0.1 : 0.05)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(isOpen(step) ? Theme.ink.opacity(0.5) : Theme.hair))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .hoverLift(accent: Theme.ink, cornerRadius: 14, scale: 1.01)
    }

    private func isOpen(_ step: Step) -> Bool {
        model.panel == .step(step.title)
    }
}
