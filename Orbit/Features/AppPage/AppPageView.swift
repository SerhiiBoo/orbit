import OrbitCore
import SwiftUI

/// One app: header, path line, then Now / Next+Later / Devices, Links and Notes.
struct AppPageView: View {
    @Environment(AppModel.self) private var model
    let cardID: String
    /// Log lines new since the previous look, read before this visit counts as a look.
    @State private var since: [LogLine]?

    var body: some View {
        if let card = model.card(cardID) {
            page(card)
        } else {
            Text("This app's card isn't in the folder any more.")
                .font(Theme.plain(13)).foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func page(_ card: Card) -> some View {
        let accent = Color(cardAccent: card.accent)
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AppHeader(card: card, accent: accent, since: since ?? model.store.sinceLooked(card.id))
                PathLine(card: card, accent: accent)
                    .frame(height: 140)
                    .padding(.horizontal, 40)
                    .padding(.top, 28)
                HStack(alignment: .top, spacing: 28) {
                    NowCard(card: card, accent: accent)
                    VStack(alignment: .leading, spacing: 14) {
                        NextList(card: card)
                        LaterList(card: card)
                    }
                    .frame(width: 330, alignment: .topLeading)
                    VStack(alignment: .leading, spacing: 44) {
                        DevicesBlock(card: card, accent: accent, installs: model.installs(card), actions: card.actions) { _ in }
                        LinksRow(card: card)
                        NotesLine(card: card)
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .padding(.top, 34)
            }
            .padding(.horizontal, 44)
            .padding(.top, 92)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.never)
        .ignoresSafeArea(.container, edges: .top)
        .onAppear { opened(card) }
    }

    private func opened(_ card: Card) {
        if case .appCosts = model.route { model.panel = .appCosts }
        guard !model.isSnapshot else { return }
        since = model.store.sinceLooked(card.id)
        model.store.markOpened(card.id)
    }
}
