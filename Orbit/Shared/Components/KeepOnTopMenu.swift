import SwiftUI

/// Right-click "Keep on top" / "Stop keeping on top" for an app.
private struct KeepOnTopMenu: ViewModifier {
    @Environment(AppModel.self) private var model
    let cardID: String

    func body(content: Content) -> some View {
        content.contextMenu {
            if model.isPinned(cardID) {
                Button("Stop keeping on top", systemImage: "pin.slash") { model.keepOnTop(cardID, false) }
            } else {
                Button("Keep on top", systemImage: "pin") { model.keepOnTop(cardID, true) }
            }
        }
    }
}

extension View {
    func keepOnTopMenu(_ cardID: String) -> some View {
        modifier(KeepOnTopMenu(cardID: cardID))
    }
}
