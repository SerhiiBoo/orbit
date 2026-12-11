import Foundation

/// A card's command runs only after Serhii approved that exact `run` text in that exact folder.
/// A changed text or a changed `repo:` no longer matches, so it asks again.
public enum ActionApproval {
    public struct Approved: Codable, Equatable, Sendable {
        public var run: String
        public var folder: String

        public init(run: String, folder: String) {
            self.run = run
            self.folder = folder
        }
    }

    static let prefix = "orbit.approved."

    /// The ids go in as a JSON array, so `a` + `b.c` and `a.b` + `c` get different keys.
    public static func key(cardID: String, actionID: String) -> String {
        let data = (try? JSONEncoder().encode([cardID, actionID])) ?? Data()
        return prefix + String(decoding: data, as: UTF8.self)
    }

    /// The repo path with `~` expanded and symlinks resolved: the folder the command runs in.
    public static func folder(_ repo: String) -> String {
        URL(filePath: (repo as NSString).expandingTildeInPath).resolvingSymlinksInPath().path(percentEncoded: false)
    }

    public static func approved(cardID: String, actionID: String, defaults: UserDefaults) -> Approved? {
        guard let data = defaults.data(forKey: key(cardID: cardID, actionID: actionID)) else { return nil }
        return try? JSONDecoder().decode(Approved.self, from: data)
    }

    public static func isApproved(cardID: String, action: CardAction, repo: String?, defaults: UserDefaults) -> Bool {
        guard let repo else { return false }
        return approved(cardID: cardID, actionID: action.id, defaults: defaults)
            == Approved(run: action.run, folder: folder(repo))
    }

    public static func approve(cardID: String, action: CardAction, repo: String, defaults: UserDefaults) {
        let approved = Approved(run: action.run, folder: folder(repo))
        guard let data = try? JSONEncoder().encode(approved) else { return }
        defaults.set(data, forKey: key(cardID: cardID, actionID: action.id))
    }
}
