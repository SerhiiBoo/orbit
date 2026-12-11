import Foundation
import Observation

/// The only reader and writer of card files: loads the cards folder, watches it, applies edits.
@MainActor
@Observable
public final class CardStore {
    public private(set) var cards: [Card] = []
    public private(set) var shared: Card?
    /// Cards whose file is still an iCloud placeholder.
    public private(set) var loading: Set<String> = []

    public let folder: URL
    private let state: ViewState
    /// Hash of each card file's text as last loaded.
    private var hashes: [String: String] = [:]
    @ObservationIgnored private var watcher: FolderWatcher?

    public init(folder: URL, defaults: UserDefaults) {
        // ~/brain is a symlink into iCloud Drive; FSEvents reports real paths.
        self.folder = folder.resolvingSymlinksInPath()
        self.state = ViewState(defaults: defaults)
        reload()
        watcher = FolderWatcher(folder: self.folder) { [weak self] in
            self?.reload()
        }
    }

    public func fileURL(_ cardID: String) -> URL {
        folder.appending(path: cardID + ".md")
    }

    // MARK: Reading

    public func reload() {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        var loaded: [Card] = []
        var sharedCard: Card?
        var newHashes: [String: String] = [:]
        var waiting: Set<String> = []
        for name in names {
            if let id = Self.placeholderID(name) {
                waiting.insert(id)
                try? FileManager.default.startDownloadingUbiquitousItem(at: fileURL(id))
                continue
            }
            guard name.hasSuffix(".md"), !Self.isConflictCopy(name) else { continue }
            let id = String(name.dropLast(3))
            guard let text = try? CoordinatedFile.read(fileURL(id)) else { continue }
            let card = CardParser.parse(text, id: id)
            // Other notes may sit in the folder; a card has a name.
            guard !card.name.isEmpty else { continue }
            newHashes[id] = ViewState.hash(text)
            if id == OrbitFiles.sharedID {
                sharedCard = card
            } else {
                loaded.append(card)
            }
        }
        cards = loaded.sorted(by: Self.order)
        shared = sharedCard
        hashes = newHashes
        loading = waiting.subtracting(newHashes.keys)
    }

    /// `.vivi.md.icloud` → "vivi".
    static func placeholderID(_ name: String) -> String? {
        guard name.hasPrefix("."), name.hasSuffix(".md.icloud") else { return nil }
        return String(name.dropFirst().dropLast(".md.icloud".count))
    }

    /// iCloud names conflict copies `vivi 2.md`, `vivi 3.md`.
    static func isConflictCopy(_ name: String) -> Bool {
        let base = name.dropLast(3)
        guard let space = base.lastIndex(of: " ") else { return false }
        let suffix = base[base.index(after: space)...]
        return !suffix.isEmpty && suffix.allSatisfy(\.isNumber)
    }

    private static func order(_ a: Card, _ b: Card) -> Bool {
        if a.status != b.status { return a.status == .active }
        switch (a.updated, b.updated) {
        case let (left?, right?) where left != right: return left > right
        case (.some, nil): return true
        case (nil, .some): return false
        default: return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    // MARK: Writing

    /// Re-reads the file, applies the edit and writes it back, so an edit made in Obsidian
    /// or by an agent a moment ago is kept.
    public func edit(_ cardID: String, _ edit: CardEdit) throws {
        let written = try CoordinatedFile.update(fileURL(cardID)) { CardWriter.apply(edit, to: $0) }
        state.setOwnHash(ViewState.hash(written), for: cardID)
        reload()
    }

    // MARK: Updated and since you looked

    public func markOpened(_ cardID: String) {
        guard let hash = hashes[cardID] else { return }
        state.setOpened(cardID, hash: hash, date: Date())
    }

    /// The file changed since Serhii last opened the card, and not by Orbit's own write.
    public func isUpdated(_ cardID: String) -> Bool {
        guard let current = hashes[cardID] else { return false }
        return current != state.opened(cardID)?.hash && current != state.ownHash(cardID)
    }

    /// Log lines dated on or after the day of the last open, newest first, at most 3.
    public func sinceLooked(_ cardID: String) -> [LogLine] {
        guard let card = card(cardID) else { return [] }
        let newest = card.log.sorted { $0.date > $1.date }
        guard let opened = state.opened(cardID)?.date else { return Array(newest.prefix(3)) }
        let day = Calendar.current.startOfDay(for: opened)
        return Array(newest.filter { $0.date >= day }.prefix(3))
    }

    public func card(_ cardID: String) -> Card? {
        cardID == OrbitFiles.sharedID ? shared : cards.first { $0.id == cardID }
    }
}
