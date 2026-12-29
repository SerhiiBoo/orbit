import OrbitCore
import SwiftUI

/// One app: header, path line, then Now and Since you looked / Next+Later / Devices, Links and Notes.
struct AppPageView: View {
    @Environment(AppModel.self) private var model
    let cardID: String
    /// Log lines new since the previous look, read before this visit counts as a look.
    @State private var since: [LogLine]?
    /// Width of the three columns; Now and Next grow and shrink with it in the design's proportions.
    @State private var columnsWidth: CGFloat = AppPageView.designColumnsWidth
    /// The columns' width in the approved 1440 × 900 window: 1440 − sidebar 232 − margins 88.
    private static let designColumnsWidth: CGFloat = 1120
    nonisolated private static let margin: CGFloat = 44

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
            // Takes the window's width, never the content's, so wide content can't push the sidebar out.
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width - Self.margin * 2 } action: { width in
                if abs(width - columnsWidth) > 1 { columnsWidth = width }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .modifier(PauseHoverWhileScrolling())
            .ignoresSafeArea(.container, edges: .top)
            // The add-step field opens at the bottom of a long column; keep it in view.
            .task(id: model.panel == .addStep) {
                guard model.panel == .addStep else { return }
                try? await Task.sleep(for: .milliseconds(50))
                withAnimation { proxy.scrollTo(AddStepField.scrollID, anchor: .bottom) }
            }
        }
        .onAppear { opened(card) }
        .task(id: card.id) { await model.keys.load(card) }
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
        } else if model.panel == .moreLinks, let current = model.card(cardID) {
            AllLinksPopover(card: current)
        } else if model.panel == .keys, let current = model.card(cardID) {
            KeysSheet(card: current)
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
                case .approve, .output, .moreLinks, .keys: return true
                default: return false
                }
            },
            set: { shown in
                guard !shown else { return }
                switch model.panel {
                case .approve, .output, .moreLinks, .keys: model.panel = nil
                default: break
                }
            }
        )
    }

    private func content(_ card: Card) -> some View {
        let accent = Color(cardAccent: card.accent)
        let scale = columnsWidth / AppPageView.designColumnsWidth
        return VStack(alignment: .leading, spacing: 0) {
            AppHeader(card: card, accent: accent)
            renewalLines(model.renewals(card))
            PathLine(card: card, accent: accent)
                .frame(height: 140)
                .padding(.horizontal, 40)
                .padding(.top, 16)
            HStack(alignment: .top, spacing: 28 * scale) {
                VStack(alignment: .leading, spacing: 30) {
                    NowCard(card: card, accent: accent, width: (290 * scale).rounded())
                        .fixedSize(horizontal: false, vertical: true)
                    SinceLooked(card: card, accent: accent, lines: since ?? model.store.sinceLooked(card.id))
                }
                .frame(width: (290 * scale).rounded())
                VStack(alignment: .leading, spacing: 14) {
                    NextList(card: card)
                    LaterList(card: card)
                }
                .frame(width: (330 * scale).rounded(), alignment: .topLeading)
                VStack(alignment: .leading, spacing: 30) {
                    DevicesBlock(
                        card: card, accent: accent, installs: model.installs(card), actions: card.actions,
                        runner: model.runner(card.id), version: version(card),
                        nameWidth: (96 * min(1, scale)).rounded(),
                        onRun: { model.requestRun(card.id, $0) },
                        onShowOutput: { model.panel = .output }
                    )
                    LinksRow(card: card)
                    MediaRow(card: card)
                    NotesLine(card: card)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(.top, 28)
        }
        .padding(.horizontal, Self.margin)
        .padding(.top, 76)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    /// Drawn in the gap above the path, so the page keeps its height; starts under the app's state, past the ring.
    @ViewBuilder
    private func renewalLines(_ renewals: [Renewal]) -> some View {
        if !renewals.isEmpty {
            let height: CGFloat = 23
            HStack(spacing: 18) {
                ForEach(Array(renewals.enumerated()), id: \.offset) { RenewalLine(renewal: $0.element) }
            }
            .padding(.leading, 113)
            .padding(.top, 8)
            .frame(height: height)
            .padding(.bottom, -height)
        }
    }

    /// Snapshot runs draw the sheet inline instead.
    private var capShown: Binding<Bool> {
        Binding(
            get: {
                guard !model.isSnapshot, case .cap = model.panel else { return false }
                return true
            },
            set: { shown in
                if !shown, case .cap = model.panel { model.closeCap() }
            }
        )
    }

    private func opened(_ card: Card) {
        // The costs route opens the popover once; a page that appears again shows without it.
        if case .appCosts(let id) = model.route {
            model.route = .app(id)
            model.panel = .appCosts
        }
        guard !model.isSnapshot else { return }
        since = model.store.sinceLooked(card.id)
        model.store.markOpened(card.id)
    }
}
