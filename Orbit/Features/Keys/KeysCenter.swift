import Foundation
import Observation
import OrbitCore

/// The Keys section's state for every app: each app's `secrets.yml`, the status of its keys, and
/// pushes. Values stay in the Keychain and in the push tools; this type only ever holds hashes.
@MainActor
@Observable
final class KeysCenter {
    struct AppKeys: Equatable {
        /// Nil when the repo has no `secrets.yml`.
        var manifest: KeyManifest?
        var error: String?
        var rows: [KeyRow] = []
        var checked: Date?
        var busy: Busy?
        /// The last push or check: "Pushed ✓" or why it failed.
        var outcome: Outcome?

        var missing: Int { rows.filter { $0.status == .missing }.count }
        var toPush: Int { rows.filter { $0.status == .set || $0.status == .outdated }.count }
        var pushed: Int { rows.filter { $0.status == .pushed }.count }
    }

    enum Busy: Equatable {
        case checking
        case pushing
    }

    struct Outcome: Equatable {
        var ok: Bool
        var text: String
        /// Key name → why its push failed.
        var failures: [String: String] = [:]
    }

    /// The push waiting for Serhii to approve where the keys go, with the plan he was shown.
    struct PendingPush: Equatable {
        var cardID: String
        var names: Set<String>?
        var plan: [String]
    }

    /// Keychain prefix for `-seed` runs and checks, apart from the real `orbit.` items.
    static let seedPrefix = "orbit-seed"

    private(set) var apps: [String: AppKeys] = [:]
    var pendingApproval: PendingPush?
    @ObservationIgnored let vault: KeyVault
    /// Seed runs point at no real project: they read and write repo files only.
    @ObservationIgnored let online: Bool
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cards: URL

    init(vault: KeyVault, online: Bool, defaults: UserDefaults, cards: URL) {
        self.vault = vault
        self.online = online
        self.defaults = defaults
        self.cards = cards
        KeyBook.removeLeftoverTempFiles()
    }

    func keys(_ cardID: String) -> AppKeys? { apps[cardID] }

    /// Every app with a repo, so the Overview, sidebar and menu bar can show missing keys.
    func loadAll(_ cards: [Card]) async {
        for card in cards where card.repo != nil { await load(card) }
    }

    /// Reads the manifest and the Keychain (attributes only) with the last check's digests.
    func load(_ card: Card) async {
        guard let repo = card.repo, apps[card.id]?.busy == nil else { return }
        let id = card.id
        let vault = vault
        let read = await Self.offPool { () -> (KeyManifest?, String?) in
            switch KeyBook.manifest(repo: repo) {
            case nil: return (nil, nil)
            case .failure(let error): return (nil, error.localizedDescription)
            case .success(let manifest): return (manifest, nil)
            }
        }
        // A check or push may have started or ended meanwhile; read the cache it left now.
        guard apps[id]?.busy == nil else { return }
        let cached = KeyApproval.cachedRemote(app: id, defaults: defaults) ?? KeyRemote()
        let rows = await Self.offPool { () -> [KeyRow] in
            read.0.map { KeyBook(app: id, repo: repo, manifest: $0, vault: vault).rows(remote: cached) } ?? []
        }
        guard apps[id]?.busy == nil else { return }
        var keys = apps[id] ?? AppKeys()
        keys.manifest = read.0
        keys.error = read.1
        keys.rows = rows
        keys.checked = cached.checked
        apps[id] = keys
        writeStatus(id)
    }

    /// When the Keys open: checks again if the last check is older than 10 minutes, had errors, or
    /// doesn't cover a key secrets.yml lists now, so the page never shows an old answer.
    func checkIfStale(_ card: Card) async {
        guard online, let keys = apps[card.id], keys.manifest != nil else { return }
        let cached = KeyApproval.cachedRemote(app: card.id, defaults: defaults)
        let old = (cached?.checked).map { Date().timeIntervalSince($0) > 10 * 60 } ?? true
        let unknown = keys.rows.contains { row in row.targets.contains { $0.state == .unknown } }
        if old || cached?.errors.isEmpty == false || unknown { await check(card) }
    }

    /// Asks every target what it holds (Supabase, Vault, repo files).
    func check(_ card: Card) async {
        guard let book = book(card), apps[card.id]?.busy == nil else { return }
        apps[card.id]?.busy = .checking
        let online = online
        let remote = await Self.offPool { book.check(online: online) }
        finishCheck(card.id, book, remote)
        if let error = remote.errors.values.first {
            apps[card.id]?.outcome = Outcome(ok: false, text: "Couldn't check: \(error)")
        } else {
            apps[card.id]?.outcome = nil
        }
    }

    func needsApproval(_ card: Card) -> Bool {
        guard let repo = card.repo, let manifest = apps[card.id]?.manifest else { return false }
        return !KeyApproval.isApproved(app: card.id, manifest: manifest, repo: repo, defaults: defaults)
    }

    /// Pushes now, or first asks for approval of the keys' targets when they are new or changed.
    func requestPush(_ card: Card, names: Set<String>? = nil) {
        guard let manifest = apps[card.id]?.manifest else { return }
        if needsApproval(card) {
            pendingApproval = PendingPush(cardID: card.id, names: names, plan: KeyApproval.plan(manifest))
        } else {
            Task { await push(card, names: names) }
        }
    }

    /// Approves only the plan that was on screen; a secrets.yml changed meanwhile asks again.
    func approveAndPush(_ card: Card) {
        guard let pending = pendingApproval, pending.cardID == card.id,
              let repo = card.repo, let manifest = apps[card.id]?.manifest else { return }
        guard KeyApproval.plan(manifest) == pending.plan else {
            pendingApproval = PendingPush(cardID: card.id, names: pending.names, plan: KeyApproval.plan(manifest))
            apps[card.id]?.outcome = Outcome(ok: false, text: "secrets.yml changed; look at the list again")
            return
        }
        pendingApproval = nil
        KeyApproval.approve(app: card.id, manifest: manifest, repo: repo, defaults: defaults)
        Task { await push(card, names: pending.names) }
    }

    /// Sends the keys (all when `names` is nil) to their targets, then checks again.
    private func push(_ card: Card, names: Set<String>?) async {
        guard let book = book(card), apps[card.id]?.busy == nil, !needsApproval(card) else { return }
        apps[card.id]?.busy = .pushing
        apps[card.id]?.outcome = nil
        let online = online
        let (failures, remote) = await Self.offPool { (book.push(names, online: online), book.check(online: online)) }
        finishCheck(card.id, book, remote)
        let rows = apps[card.id]?.rows ?? []
        var all = failures
        // The push said OK but a target still holds something else: report it, never the value.
        for row in rows where (names?.contains(row.spec.name) ?? true) && all[row.spec.name] == nil {
            if let target = row.targets.first(where: { $0.state == .differs })?.target {
                all[row.spec.name] = "\(target.label) holds a different value after the push"
            }
        }
        let tried = rows.filter { (names?.contains($0.spec.name) ?? true) && $0.fingerprint != nil }.count
        apps[card.id]?.outcome = all.isEmpty
            ? Outcome(ok: true, text: tried == 1 ? "Pushed ✓" : "Pushed \(tried) keys ✓")
            : Outcome(ok: false, text: all.count == 1 ? "1 key failed" : "\(all.count) keys failed", failures: all)
    }

    /// A dropped or chosen file (a .p8): its text goes straight to the Keychain.
    func storeFile(_ url: URL, for key: KeySpec, card: Card) async {
        let read = await Self.offPool { () -> String? in
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 64 * 1024 else { return nil }
            return try? String(contentsOf: url, encoding: .utf8)
        }
        guard let text = read else {
            apps[card.id]?.outcome = Outcome(ok: false, text: "\(url.lastPathComponent) isn't a small text file")
            return
        }
        await store(text, for: key, card: card)
    }

    func store(_ value: String, for key: KeySpec, card: Card) async {
        guard let book = book(card), apps[card.id]?.busy == nil else { return }
        do {
            try book.store(value, for: key)
            apps[card.id]?.outcome = nil
        } catch {
            apps[card.id]?.outcome = Outcome(ok: false, text: error.localizedDescription)
        }
        await load(card)
    }

    func generate(_ key: KeySpec, card: Card) async {
        guard let book = book(card), apps[card.id]?.busy == nil else { return }
        do {
            try book.generate(key)
            apps[card.id]?.outcome = nil
        } catch {
            apps[card.id]?.outcome = Outcome(ok: false, text: error.localizedDescription)
        }
        await load(card)
    }

    private func book(_ card: Card) -> KeyBook? {
        guard let repo = card.repo, let manifest = apps[card.id]?.manifest else { return nil }
        return KeyBook(app: card.id, repo: repo, manifest: manifest, vault: vault)
    }

    private func finishCheck(_ id: String, _ book: KeyBook, _ remote: KeyRemote) {
        var remote = remote
        // Seed runs never ask Supabase: keep what the last real (or sample) check saw.
        if !online, let cached = KeyApproval.cachedRemote(app: id, defaults: defaults) {
            for (slot, digest) in cached.digests where remote.digests[slot] == nil && remote.errors[slot] != nil {
                remote.digests[slot] = digest
                remote.errors[slot] = nil
            }
        }
        KeyApproval.cache(remote, app: id, defaults: defaults)
        apps[id]?.rows = book.rows(remote: remote)
        apps[id]?.checked = remote.checked
        apps[id]?.busy = nil
        writeStatus(id)
    }

    private func writeStatus(_ id: String) {
        guard let keys = apps[id], keys.manifest != nil else { return }
        KeyStatusFile.write(keys.rows, cards: cards, app: id)
    }

    /// Keychain, file and CLI work on a GCD thread, so a 90-second CLI run never holds a thread of
    /// Swift's shared pool.
    private static func offPool<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(returning: work()) }
        }
    }
}
