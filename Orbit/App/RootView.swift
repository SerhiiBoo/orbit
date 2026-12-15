import OrbitCore
import SwiftUI

/// Native split view: sidebar on the left, the page for the current route on the right.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @State private var columns: NavigationSplitViewVisibility = LaunchOptions.current.hideSidebar ? .detailOnly : .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            SidebarView()
                .navigationSplitViewColumnWidth(232)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(alignment: .topLeading) { pageBackground }
                .toolbar {
                    if columns == .detailOnly {
                        ToolbarItem(placement: .navigation) { projectsButton }
                    }
                    ToolbarItem(placement: .primaryAction) { searchButton }
                }
                // Pages run up to the window top under the toolbar, as in the approved screens.
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .foregroundStyle(Theme.text)
        #if DEBUG
        .overlay { SnapshotPanels() }
        #endif
        .overlay {
            if model.paletteShown { PaletteView() }
        }
        .onChange(of: model.panel, initial: true) { _, panel in openMedia(panel) }
        .alert("Not saved", isPresented: errorShown) {
            Button("OK") { model.editError = nil }
        } message: {
            Text(model.editError ?? "")
        }
    }

    /// The media panel opens as its own window; snapshots draw it inline instead.
    private func openMedia(_ panel: Panel?) {
        guard !model.isSnapshot, case .media(let name) = panel, let id = model.route.cardID else { return }
        model.panel = nil
        model.mediaRequest = MediaRequest(cardID: id, preview: name)
        openWindow(id: MediaWindow.id, value: id)
    }

    @ViewBuilder
    private var detail: some View {
        switch model.route {
        case .overview, .palette:
            OverviewView().pageEnter()
        case .shared:
            SharedPageView().pageEnter()
        case .history:
            HistoryPageView().pageEnter()
        case .keys:
            KeysPageView().pageEnter()
        case .app(let id), .appCosts(let id):
            AppPageView(cardID: id).pageEnter().id(id)
        }
    }

    /// An app page glows in its accent from the top left, up under the toolbar; the Overview in its first app's.
    private var pageBackground: some View {
        ZStack(alignment: .topLeading) {
            Theme.background
            if let card = glowCard {
                Glow(color: Color(cardAccent: card.accent), radius: 460).offset(x: -300, y: -400)
            }
        }
        // The light changes colour softly when another app opens.
        .animation(.easeInOut(duration: 0.5), value: glowCard?.id)
        .clipped()
        // Up under the toolbar, but not under the sidebar.
        .ignoresSafeArea(edges: .top)
    }

    private var glowCard: Card? {
        switch model.route {
        case .overview, .palette: model.focusCard
        default: model.route.cardID.flatMap(model.card)
        }
    }

    private var searchButton: some View {
        Button {
            model.paletteShown.toggle()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                Text("⌘K").font(Theme.rounded(11, .semibold))
            }
            .padding(.horizontal, 6)
        }
        .keyboardShortcut("k", modifiers: .command)
        .help("Find an app or link")
    }

    /// With the sidebar hidden, the way back to the list of projects: shows the sidebar again.
    private var projectsButton: some View {
        Button {
            withAnimation { columns = .all }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").font(Theme.plain(12, .semibold))
                Text("Projects").font(Theme.plain(13, .semibold))
            }
        }
        .help("Show the projects")
    }

    private var errorShown: Binding<Bool> {
        Binding(get: { model.editError != nil }, set: { if !$0 { model.editError = nil } })
    }
}
