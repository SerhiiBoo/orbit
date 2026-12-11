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
        if let path = options.snapshotPath {
            Snapshot.render(PlaceholderView(), size: Snapshot.windowSize, to: path)
        }
        #endif
        OrbitApp.main()
    }
}

struct OrbitApp: App {
    var body: some Scene {
        WindowGroup("Orbit") {
            PlaceholderView()
                .frame(minWidth: 1200, minHeight: 780)
                .preferredColorScheme(LaunchOptions.current.appearance)
        }
    }
}

struct PlaceholderView: View {
    var body: some View {
        VStack(spacing: 8) {
            Text("Orbit")
                .font(.system(size: 34, weight: .semibold, design: .rounded))
            Text(AppInfo.version)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            if let route = LaunchOptions.current.route {
                Text(route)
                    .font(.system(size: 13))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
