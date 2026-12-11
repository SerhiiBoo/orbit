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
        ScrollViewReader { proxy in
            ScrollView {
                content(card)
            }
            .scrollIndicators(.never)
            .ignoresSafeArea(.container, edges: .top)
            // The add-step field opens at the bottom of a long column; keep it in view.
            .task(id: model.panel == .addStep) {
                guard model.panel == .addStep else { return }
                try? await Task.sleep(for: .milliseconds(50))
                withAnimation { proxy.scrollTo(AddStepField.scrollID, anchor: .bottom) }
            }
        }
        .onAppear { opened(card) }
        .sheet(isPresented: capShown) {
            if case .cap(let title) = model.panel, let current = model.card(cardID) {
                CapSheet(card: current, newTitle: title)
            }
        }
        .sheet(isPresented: actionSheetShown) {
            actionSheet
        }
    }

    @ViewBuilder
    private var actionSheet: some View {
        if case .approve(let actionID) = model.panel, let current = model.card(cardID),
           let action = current.actions.first(where: { $0.id == actionID }) {
            ApprovalSheet(card: current, action: action)
        } else if model.panel == .output {
            OutputSheet(runner: model.runner(cardID))
        }
    }

    /// "0.102.1 (233)" from the repo's project.yml, if it has one.
    private func version(_ card: Card) -> String? {
        guard let info = model.repo(card.id), let version = info.version else { return nil }
        return info.build.map { "\(version) (\($0))" } ?? version
    }

    /// The approval and output sheets; snapshot runs draw them inline instead.
    private var actionSheetShown: Binding<Bool> {
        Binding(
            get: {
                guard !model.isSnapshot else { return false }
                switch model.panel {
                case .approve, .output: return true
                default: return false
                }
            },
            set: { shown in
                guard !shown else { return }
                switch model.panel {
                case .approve, .output: model.panel = nil
                default: break
                }
            }
        )
    }

    private func content(_ card: Card) -> some View {
        let accent = Color(cardAccent: card.accent)
        return VStack(alignment: .leading, spacing: 0) {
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
                    DevicesBlock(
                        card: card, accent: accent, installs: model.installs(card), actions: card.actions,
                        runner: model.runner(card.id), version: version(card),
                        onRun: { model.requestRun(card.id, $0) },
                        onShowOutput: { model.panel = .output }
                    )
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

    /// Snapshot runs draw the sheet inline instead.
    private var capShown: Binding<Bool> {
        Binding(
            get: {
                guard !model.isSnapshot, case .cap = model.panel else { return false }
                return true
            },
            set: { shown in
                if !shown, case .cap = model.panel { model.panel = .addStep }
            }
        )
    }

    private func opened(_ card: Card) {
        if case .appCosts = model.route { model.panel = .appCosts }
        guard !model.isSnapshot else { return }
        since = model.store.sinceLooked(card.id)
        model.store.markOpened(card.id)
    }
}
