import OrbitCore
import SwiftUI

/// Wraps a step's view: a click opens the step popover, and the step can be dragged to another place.
struct StepDrag<Content: View>: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let step: Step
    @ViewBuilder let content: Content

    var body: some View {
        content
            .onTapGesture { model.panel = .step(step.title) }
            .pointerStyle(.link)
            .draggable(step.title)
            .panelPopover(.step(step.title), edge: .trailing) {
                StepPopover(card: card, step: step)
            }
    }
}

/// Moves a dropped step to an open index; the writer marks it 📌.
private struct StepDrop: ViewModifier {
    @Environment(AppModel.self) private var model
    let card: Card
    let index: Int

    func body(content: Content) -> some View {
        content.dropDestination(for: String.self) { titles, _ in
            guard let title = titles.first,
                  let from = card.openSteps.firstIndex(where: { $0.title == title }),
                  from != index else { return false }
            Task { await model.edit(card.id, .moveStep(title: title, toOpenIndex: index)) }
            return true
        }
    }
}

extension View {
    /// Steps dropped here move to this open index.
    func stepDrop(card: Card, toOpenIndex index: Int) -> some View {
        modifier(StepDrop(card: card, index: index))
    }
}
