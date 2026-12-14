import SwiftUI

/// Snapshot and round-trip runs must never start `NSApp.run()`, which can take focus,
/// so they branch off here before the SwiftUI app starts.
@main
enum OrbitMain {
    @MainActor
    static func main() {
        #if DEBUG
        let options = LaunchOptions.current
        if options.roundTrip {
            RoundTrip.run()
        }
        if options.editRun, options.seed {
            let model = AppSetup.makeModel()
            Snapshot.pump(timeout: 10) { await AppSetup.prepare(model) }
            EditRun.run(model)
        }
        if options.actionCheck, options.seed {
            let model = AppSetup.makeModel()
            Snapshot.pump(timeout: 10) { await AppSetup.prepare(model) }
            ActionCheck.run(model)
        }
        if CommandLine.arguments.contains("-aiCheck"), options.seed {
            let model = AppSetup.makeModel()
            Snapshot.pump(timeout: 10) { await AppSetup.prepare(model) }
            AICheck.run(model)
        }
        if let path = options.snapshotPath {
            let model = AppSetup.makeModel()
            Snapshot.pump(timeout: 10) { await AppSetup.prepare(model) }
            // The page draws once, so the on-device model's answers are fetched first.
            if model.route == .overview {
                Snapshot.pump(timeout: 40) { await TodayBrief.shared.prepare(model.orderedCards) }
            }
            if let card = model.route.cardID.flatMap(model.card) {
                Snapshot.pump(timeout: 40) {
                    await LinkCategories.shared.sort(card.links)
                    await SinceSummaries.shared.prepare(app: card.name, lines: model.store.sinceLooked(card.id))
                }
            }
            if options.route == "settings" {
                let settings = SettingsView().preferredColorScheme(options.appearance ?? .dark)
                Snapshot.render(settings, size: options.snapshotSize ?? CGSize(width: 420, height: 220), to: path)
            }
            if options.route == "menubar" {
                Snapshot.pump(timeout: 10) { await model.refreshRepos() }
                let panel = MenuBarPanel()
                    .environment(model)
                    .preferredColorScheme(options.appearance ?? .dark)
                Snapshot.render(panel, size: options.snapshotSize ?? CGSize(width: MenuBarPanel.width, height: 700), to: path)
            }
            let view = RootView()
                .environment(model)
                .preferredColorScheme(options.appearance ?? .dark)
            Snapshot.render(view, size: options.snapshotSize ?? Snapshot.windowSize, to: path)
        }
        #endif
        OrbitApp.main()
    }
}

struct OrbitApp: App {
    static let mainWindow = "main"
    @State private var model: AppModel
    @AppStorage(MenuBarSetting.key) private var showMenuBar = true

    init() {
        let model = AppSetup.makeModel()
        _model = State(initialValue: model)
        // Started here, not by the window: the menu bar panel needs the cards with the window closed.
        Task { await AppSetup.prepare(model) }
        // Also with the window closed, so the menu bar's flags stay current.
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in await model.refreshRepos() }
        }
    }

    var body: some Scene {
        Window("Orbit", id: Self.mainWindow) {
            RootView()
                .environment(model)
                .frame(minWidth: 1200, minHeight: 780)
                .preferredColorScheme(LaunchOptions.current.appearance)
        }
        // A new window takes most of the screen, centred; a window Serhii resized keeps his size.
        .defaultWindowPlacement { _, context in
            let screen = context.defaultDisplay.visibleRect
            let size = CGSize(width: max(1200, screen.width * 0.88), height: max(780, screen.height * 0.9))
            return WindowPlacement(.center, size: size)
        }
        MenuBarExtra(isInserted: $showMenuBar) {
            MenuBarPanel()
                .environment(model)
                .preferredColorScheme(LaunchOptions.current.appearance)
        } label: {
            MenuBarLabel().environment(model)
        }
        .menuBarExtraStyle(.window)
        Settings {
            SettingsView()
                .preferredColorScheme(LaunchOptions.current.appearance)
        }
    }
}
