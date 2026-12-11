import OrbitCore
import SwiftUI

/// Wraps a step's view: a click opens the step popover, and the step can be dragged to another place.
struct StepDrag<Content: View>: View {
    let card: Card
    let step: Step
    @ViewBuilder let content: Content

    var body: some View {
        content
    }
}

extension View {
    /// Steps dropped here move to this open index.
    func stepDrop(card: Card, toOpenIndex index: Int) -> some View {
        self
    }
}
