import OrbitCore
import SwiftUI

/// Which app's media to show, and which image large. Set by the page, taken by that app's media window.
struct MediaRequest: Equatable {
    let cardID: String
    let preview: String?
    let id = UUID()
}

/// An app's media in its own window, one per app, so the main window stays usable and Orbit can quit.
struct MediaWindow: View {
    static let id = "media"
    @Environment(AppModel.self) private var model
    @Environment(\.dismissWindow) private var dismissWindow
    let cardID: String
    @State private var preview: String?

    var body: some View {
        Group {
            if let card = model.card(cardID) {
                MediaSheet(card: card, previewName: $preview) {
                    dismissWindow(id: MediaWindow.id, value: cardID)
                }
                .navigationTitle(card.name + " · Media")
            } else {
                Text("This app's card isn't in the folder any more.")
                    .font(Theme.plain(13)).foregroundStyle(Theme.faint)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 760, minHeight: 560)
        .background(Theme.background)
        .onAppear { take(model.mediaRequest) }
        .onChange(of: model.mediaRequest) { _, request in take(request) }
    }

    private func take(_ request: MediaRequest?) {
        guard let request, request.cardID == cardID else { return }
        preview = request.preview
        model.mediaRequest = nil
    }
}
