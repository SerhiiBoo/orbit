import SwiftUI

/// Debug launch arguments. Release builds ignore them all.
struct LaunchOptions: Sendable {
    /// `-seed`: read a scratch copy of the bundled sample cards instead of `~/brain/cards/`.
    let seed: Bool
    /// `-seedFolder <path>`: with `-seed`, use this existing copy as it is (edit runs read it back).
    let seedFolder: String?
    /// `-seedSkip odd,overfull`: with `-seed`, leave these cards out of the copy.
    let seedSkip: [String]
    /// `-route overview|shared|totals|app/<id>|app/<id>/costs[/edit|bill|stopped]|app/<id>/add-step|step|add-link|cap|notes|palette`.
    let route: String?
    /// `-draft <text>`: text already typed in the add-step or add-link field of a route.
    let draft: String?
    /// `-snapshot <png>`: draw off screen, write the PNG, quit.
    let snapshotPath: String?
    /// `-dark` / `-light`; nil follows the system.
    let appearance: ColorScheme?
    /// `-roundtrip`: run the card format checks and quit.
    let roundTrip: Bool
    /// `-editRun`: with `-seed -seedFolder`, apply the Task 6 edits through the app's edit paths and print the card.
    let editRun: Bool
    /// `-demoRunning`: the route's app shows its first action as running (no process starts).
    let demoRunning: Bool
    /// `-actionCheck`: with `-seed`, run the command runner checks on the seed copy and quit.
    let actionCheck: Bool
    /// `-query <text>`: text already typed in the ⌘K palette.
    let query: String?
    /// `-hideSidebar`: start with the sidebar collapsed (8a).
    let hideSidebar: Bool
    /// `-pin <id>`: with `-seed`, start with this app kept on top.
    let pin: String?
    /// `-size 1726x987`: snapshot window size in points (default 1440 × 900).
    let snapshotSize: CGSize?
    /// `-now 2026-12-13T10:00`: the clock for build expiry, so seed screens look the same every day.
    let now: Date?

    static let current = LaunchOptions(arguments: CommandLine.arguments)

    init(arguments: [String]) {
        #if DEBUG
        func value(after name: String) -> String? {
            guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        seed = arguments.contains("-seed")
        seedFolder = value(after: "-seedFolder")
        seedSkip = value(after: "-seedSkip")?.split(separator: ",").map(String.init) ?? []
        route = value(after: "-route")
        draft = value(after: "-draft")
        snapshotPath = value(after: "-snapshot")
        if arguments.contains("-dark") {
            appearance = .dark
        } else if arguments.contains("-light") {
            appearance = .light
        } else {
            appearance = nil
        }
        roundTrip = arguments.contains("-roundtrip")
        editRun = arguments.contains("-editRun")
        demoRunning = arguments.contains("-demoRunning")
        actionCheck = arguments.contains("-actionCheck")
        query = value(after: "-query")
        hideSidebar = arguments.contains("-hideSidebar")
        pin = value(after: "-pin")
        let sides = value(after: "-size")?.split(separator: "x").compactMap { Double($0) } ?? []
        snapshotSize = sides.count == 2 ? CGSize(width: sides[0], height: sides[1]) : nil
        now = value(after: "-now").flatMap { try? Date($0 + ":00Z", strategy: .iso8601) }
        #else
        seed = false
        seedFolder = nil
        seedSkip = []
        route = nil
        draft = nil
        snapshotPath = nil
        appearance = nil
        roundTrip = false
        editRun = false
        demoRunning = false
        actionCheck = false
        query = nil
        hideSidebar = false
        pin = nil
        snapshotSize = nil
        now = nil
        #endif
    }
}

enum Clock {
    static var now: Date { LaunchOptions.current.now ?? Date() }
}
