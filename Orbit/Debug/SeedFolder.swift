#if DEBUG
import Foundation
import OrbitCore

/// `-seed` works on a scratch copy of the bundled cards, so edits never write into the app bundle.
@MainActor
enum SeedFolder {
    static let copy = URL(filePath: "/private/tmp/claude-501/orbit-seed")
    static let defaultsSuite = "app.orbit.mac.seed"

    /// The folder and defaults for a seed run. A fresh copy also resets the defaults,
    /// so the "updated" marks start from the same state every run.
    static func prepare(_ options: LaunchOptions) -> (folder: URL, defaults: UserDefaults, fresh: Bool)? {
        guard let defaults = UserDefaults(suiteName: defaultsSuite) else {
            print("Seed: no defaults suite")
            return nil
        }
        if let given = options.seedFolder {
            return (URL(filePath: given), defaults, false)
        }
        guard let bundled = Bundle.main.url(forResource: "SeedCards", withExtension: nil) else {
            print("Seed: no SeedCards in the bundle")
            return nil
        }
        let files = FileManager.default
        do {
            if files.fileExists(atPath: copy.path()) { try files.removeItem(at: copy) }
            try files.copyItem(at: bundled, to: copy)
            for id in options.seedSkip {
                try? files.removeItem(at: copy.appending(path: id + ".md"))
            }
        } catch {
            print("Seed: could not copy the seed cards: \(error.localizedDescription)")
            return nil
        }
        defaults.removePersistentDomain(forName: defaultsSuite)
        return (copy, defaults, true)
    }

    /// As in the approved screens: Vivi and Postboard changed since the last look, the rest didn't.
    static func stage(_ store: CardStore) {
        for card in store.cards where !["vivi", "postboard"].contains(card.id) {
            store.markOpened(card.id)
        }
    }
}
#endif
