import SwiftUI

/// Debug launch arguments. Release builds ignore them all.
struct LaunchOptions: Sendable {
    /// `-seed`: read the bundled sample cards instead of `~/brain/cards/`.
    let seed: Bool
    /// `-route overview|shared|app/<id>|app/<id>/costs|palette`.
    let route: String?
    /// `-snapshot <png>`: draw off screen, write the PNG, quit.
    let snapshotPath: String?
    /// `-dark` / `-light`; nil follows the system.
    let appearance: ColorScheme?
    /// `-roundtrip`: run the card format checks and quit.
    let roundTrip: Bool

    static let current = LaunchOptions(arguments: CommandLine.arguments)

    init(arguments: [String]) {
        #if DEBUG
        func value(after name: String) -> String? {
            guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        seed = arguments.contains("-seed")
        route = value(after: "-route")
        snapshotPath = value(after: "-snapshot")
        if arguments.contains("-dark") {
            appearance = .dark
        } else if arguments.contains("-light") {
            appearance = .light
        } else {
            appearance = nil
        }
        roundTrip = arguments.contains("-roundtrip")
        #else
        seed = false
        route = nil
        snapshotPath = nil
        appearance = nil
        roundTrip = false
        #endif
    }
}
