import SwiftUI

/// Snapshot and round-trip runs must never start `NSApp.run()`, which can take focus,
/// so they branch off here before the SwiftUI app starts.
@main
enum OrbitMain {
    @MainActor
    static func main() {
        #if DEBUG
        let options = LaunchOptions.current
        // `-quitAfter <seconds>`: test runs end on their own, even with a hung main thread.
        if let index = CommandLine.arguments.firstIndex(of: "-quitAfter"),
           index + 1 < CommandLine.arguments.count,
           let seconds = Double(CommandLine.arguments[index + 1]) {
            Thread.detachNewThread {
                Thread.sleep(forTimeInterval: seconds)
                exit(0)
            }
        }
        // `-openSettings`: open the Settings window shortly after launch.
        if CommandLine.arguments.contains("-openSettings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            }
        }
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
        if CommandLine.arguments.contains("-keysCheck"), options.seed {
            let model = AppSetup.makeModel()
            Snapshot.pump(timeout: 10) { await AppSetup.prepare(model) }
            KeysCheck.run(model)
        }
        if CommandLine.arguments.contains("-mediaCheck"), options.seed {
            let model = AppSetup.makeModel()
            Snapshot.pump(timeout: 10) { await AppSetup.prepare(model) }
            MediaCheck.run(model)
        }
        if let path = options.snapshotPath {
            let model = AppSetup.makeModel()
            Snapshot.pump(timeout: 10) { await AppSetup.prepare(model) }
            // Shared services split by work need the repos' commit counts before costs are drawn.
            if options.route?.hasPrefix("history") == true {
                Snapshot.pump(timeout: 20) { await model.refreshRepos() }
            }
            if CommandLine.arguments.contains("-shareImage") {
                ShareImageCheck.run(model, to: path)
            }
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
    @Bindable private var menuBar = MenuBarSetting.shared

    init() {
        let model = AppSetup.makeModel()
        _model = State(initialValue: model)
        // Started here, not by the window: the menu bar panel needs the cards with the window closed.
        Task { await AppSetup.prepare(model) }
        // Also with the window closed, so the menu bar's flags stay current.
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in
                model.mediaVersion += 1
                await model.refreshRepos()
            }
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
        WindowGroup("Media", id: MediaWindow.id, for: String.self) { $cardID in
            if let cardID {
                MediaWindow(cardID: cardID)
                    .environment(model)
                    .preferredColorScheme(LaunchOptions.current.appearance)
            }
        }
        .defaultSize(width: 980, height: 760)
        MenuBarExtra(isInserted: $menuBar.isShown) {
            MenuBarPanel()
                .environment(model)
                .preferredColorScheme(LaunchOptions.current.appearance)
        } label: {
            MenuBarLabel().environment(model)
        }
        .menuBarExtraStyle(.window)
        Settings {
            SettingsView()
        }
    }
}
