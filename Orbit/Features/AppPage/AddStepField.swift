import OrbitCore
import SwiftUI

/// "+ Add step"; the inline field with the you/agents switch comes with editing.
struct AddStepField: View {
    let card: Card

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "plus")
            Text("Add step")
        }
        .font(Theme.plain(12, .medium))
        .foregroundStyle(Theme.faint)
        .padding(.top, 4)
    }
}
