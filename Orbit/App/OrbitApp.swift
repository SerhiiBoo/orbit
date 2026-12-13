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
        if let path = options.snapshotPath {
            let model = AppSetup.makeModel()
            Snapshot.pump(timeout: 10) { await AppSetup.prepare(model) }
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
    @State private var model = AppSetup.makeModel()

    var body: some Scene {
        WindowGroup("Orbit") {
            RootView()
                .environment(model)
                .frame(minWidth: 1200, minHeight: 780)
                .preferredColorScheme(LaunchOptions.current.appearance)
                .task { await AppSetup.prepare(model) }
        }
        // A new window takes most of the screen, centred; a window Serhii resized keeps his size.
        .defaultWindowPlacement { _, context in
            let screen = context.defaultDisplay.visibleRect
            let size = CGSize(width: max(1200, screen.width * 0.88), height: max(780, screen.height * 0.9))
            return WindowPlacement(.center, size: size)
        }
    }
}
