import Foundation

/// Agents edit `secrets.yml`, so a push goes only where Serhii approved: the exact list of keys and
/// targets in the exact repo folder. A new key, target, project or path asks again.
public enum KeyApproval {
    static let prefix = "orbit.keys.approved."

    /// One line per key and target, sorted: what the approval sheet shows and what gets stored.
    /// It names where the value comes from too (kind, shared group, a fixed value), so an
    /// edit that swaps the value sent to an approved target also asks again.
    public static func plan(_ manifest: KeyManifest) -> [String] {
        manifest.keys.flatMap { key in key.targets.map { "\(key.name) (\(source(key))) → \($0.id)" } }.sorted()
    }

    private static func source(_ key: KeySpec) -> String {
        var words = [key.kind.rawValue]
        if let shared = key.shared { words.append("shared \(shared)") }
        // Fixed values are ids and URLs, not secrets, so the sheet shows them as they are.
        if key.kind == .fixed, let value = key.value { words.append("= \(value)") }
        if key.kind == .generated { words.append("\(key.bytes) bytes") }
        return words.joined(separator: ", ")
    }

    struct Approved: Codable, Equatable {
        var folder: String
        var plan: [String]
    }

    public static func isApproved(app: String, manifest: KeyManifest, repo: String, defaults: UserDefaults) -> Bool {
        guard let data = defaults.data(forKey: prefix + app),
              let approved = try? JSONDecoder().decode(Approved.self, from: data) else { return false }
        return approved == Approved(folder: ActionApproval.folder(repo), plan: plan(manifest))
    }

    public static func approve(app: String, manifest: KeyManifest, repo: String, defaults: UserDefaults) {
        let approved = Approved(folder: ActionApproval.folder(repo), plan: plan(manifest))
        guard let data = try? JSONEncoder().encode(approved) else { return }
        defaults.set(data, forKey: prefix + app)
    }

    /// The last check, digests only, so the page shows status before the next check ends.
    public static func cachedRemote(app: String, defaults: UserDefaults) -> KeyRemote? {
        defaults.data(forKey: "orbit.keys.remote." + app).flatMap { try? JSONDecoder().decode(KeyRemote.self, from: $0) }
    }

    public static func cache(_ remote: KeyRemote, app: String, defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(remote) else { return }
        defaults.set(data, forKey: "orbit.keys.remote." + app)
    }
}

/// `<cards>/<app>.keys-status.json`: name → missing | set | pushed, so agents can check without
/// seeing values. `expires` lists the dates from `secrets.yml`, only when there are any. Written only when it changes, so the card folder watcher doesn't loop.
public enum KeyStatusFile {
    public static func url(cards: URL, app: String) -> URL {
        cards.appending(path: "\(app).keys-status.json")
    }

    @discardableResult
    public static func write(_ rows: [KeyRow], cards: URL, app: String) -> Bool {
        var keys: [String: String] = [:]
        for row in rows {
            // Agents only need to know whether the value is in place: an older value counts as set.
            keys[row.spec.name] = row.status == .outdated ? KeyStatus.set.rawValue : row.status.rawValue
        }
        let dates = rows.reduce(into: [String: String]()) { $0[$1.spec.name] = $1.spec.expires?.text }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(dates.isEmpty ? ["keys": keys] : ["keys": keys, "expires": dates]) else { return false }
        let url = url(cards: cards, app: app)
        if (try? Data(contentsOf: url)) == data { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }
}
