import Foundation
import Observation

/// The only reader and writer of card files: loads the cards folder, watches it, applies edits.
@MainActor
@Observable
public final class CardStore {
    public private(set) var cards: [Card] = []
    public private(set) var shared: Card?
    /// Cards whose file is not downloaded from iCloud yet.
    public private(set) var loading: Set<String> = []
    /// False until the first read of the folder has finished.
    public private(set) var isLoaded = false
    /// The newest install per device for each card, read from `installs/` with the cards.
    public private(set) var installs: [String: [String: DeviceInstall]] = [:]
    /// Logged bills for each card and for `shared`, read from `costs/` with the cards.
    public private(set) var bills: [String: [Bill]] = [:]
    /// When each card file last changed on disk.
    public private(set) var changed: [String: Date] = [:]
    /// When Serhii last opened each card in Orbit.
    public private(set) var opened: [String: Date] = [:]
    /// Called on the main actor after each read of the folder is published.
    @ObservationIgnored public var onLoad: (@MainActor () -> Void)?

    public let folder: URL
    private let state: ViewState
    /// Hash of each card file's text as last loaded.
    private var hashes: [String: String] = [:]
    @ObservationIgnored private var watcher: FolderWatcher?
    /// Bumped by every read and write; a read that finishes after a newer one started is dropped.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var downloadCheck: Task<Void, Never>?

    static let downloadCheckInterval: Duration = .seconds(2)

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

    /// Starts a read of the folder; the result is published on the main actor when it's done.
    public func reload() {
        Task { await load() }
    }

    /// Reads the folder off the main actor and publishes the result.
    public func load() async {
        generation += 1
        let started = generation
        let snapshot = await Self.scan(folder)
        guard started == generation else { return }
        cards = snapshot.cards
        shared = snapshot.shared
        hashes = snapshot.hashes
        loading = snapshot.waiting
        installs = snapshot.installs
        bills = snapshot.bills
        changed = snapshot.changed
        opened = Dictionary(uniqueKeysWithValues: snapshot.cards.compactMap { card in
            state.opened(card.id).map { (card.id, $0.date) }
        })
        isLoaded = true
        scheduleDownloadCheck()
        onLoad?()
    }

    /// The folder watcher may not see a download finish, so look again while files are missing.
    private func scheduleDownloadCheck() {
        guard !loading.isEmpty, downloadCheck == nil else { return }
        downloadCheck = Task { [weak self] in
            try? await Task.sleep(for: Self.downloadCheckInterval)
            guard let self else { return }
            downloadCheck = nil
            await load()
        }
    }

    struct Snapshot: Sendable {
        var cards: [Card] = []
        var shared: Card?
        var hashes: [String: String] = [:]
        var waiting: Set<String> = []
        var installs: [String: [String: DeviceInstall]] = [:]
        var bills: [String: [Bill]] = [:]
        var changed: [String: Date] = [:]
    }

    @concurrent
    nonisolated static func scan(_ folder: URL) async -> Snapshot {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        var snapshot = Snapshot()
        var loaded: [Card] = []
        for name in names where name.hasSuffix(".md") && !isConflictCopy(name) {
            let id = String(name.dropLast(3))
            let url = folder.appending(path: name)
            let status = try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]).ubiquitousItemDownloadingStatus
            if needsDownload(status) {
                try? FileManager.default.startDownloadingUbiquitousItem(at: url)
                snapshot.waiting.insert(id)
                continue
            }
            guard let text = try? CoordinatedFile.read(url) else { continue }
            let card = CardParser.parse(text, id: id)
            // Other notes may sit in the folder; a card has a name.
            guard !card.name.isEmpty else { continue }
            snapshot.hashes[id] = ViewState.hash(text)
            snapshot.changed[id] = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            if id == OrbitFiles.sharedID {
                snapshot.shared = card
            } else {
                loaded.append(card)
            }
        }
        snapshot.cards = loaded.sorted(by: order)
        for card in loaded where !card.devices.isEmpty {
            snapshot.installs[card.id] = InstallLog.latest(folder: folder, cardID: card.id, devices: card.devices)
        }
        for id in loaded.map(\.id) + [OrbitFiles.sharedID] {
            let bills = BillLog.read(folder: folder, cardID: id)
            if !bills.isEmpty { snapshot.bills[id] = bills }
        }
        return snapshot
    }

    /// A file outside iCloud has no status and is read as is; an iCloud file is read only when current.
    public nonisolated static func needsDownload(_ status: URLUbiquitousItemDownloadingStatus?) -> Bool {
        guard let status else { return false }
        return status != .current
    }

    /// iCloud names conflict copies `vivi 2.md`, `vivi 3.md`.
    nonisolated static func isConflictCopy(_ name: String) -> Bool {
        let base = name.dropLast(3)
        guard let space = base.lastIndex(of: " ") else { return false }
        let suffix = base[base.index(after: space)...]
        return !suffix.isEmpty && suffix.allSatisfy(\.isNumber)
    }

    private nonisolated static func order(_ a: Card, _ b: Card) -> Bool {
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
    /// or by an agent a moment ago is kept. Throws `CardStoreError` when the edit changes nothing.
    public func edit(_ cardID: String, _ edit: CardEdit) throws {
        let change = try CoordinatedFile.update(fileURL(cardID)) { CardWriter.apply(edit, to: $0) }
        try finish(cardID, edit, change)
    }

    /// The same as `edit`, with the coordinated read and write off the main actor.
    public func write(_ cardID: String, _ edit: CardEdit) async throws {
        let change = try await Self.update(fileURL(cardID), edit)
        try finish(cardID, edit, change)
    }

    @concurrent
    private nonisolated static func update(_ url: URL, _ edit: CardEdit) async throws -> CoordinatedFile.Change {
        try CoordinatedFile.update(url) { CardWriter.apply(edit, to: $0) }
    }

    private func finish(_ cardID: String, _ edit: CardEdit, _ change: CoordinatedFile.Change) throws {
        guard change.before != change.after else { throw Self.refusal(edit, in: change.before) }
        rememberOwnWrite(cardID, change)
        publish(change.after, for: cardID)
        reload()
    }

    private func rememberOwnWrite(_ cardID: String, _ change: CoordinatedFile.Change) {
        // Only when Serhii had seen the text this edit started from; otherwise an outside
        // change he hasn't seen would lose its "updated" dot.
        let before = ViewState.hash(change.before)
        if before == state.opened(cardID)?.hash || before == state.ownHash(cardID) {
            state.setOwnHash(ViewState.hash(change.after), for: cardID)
        }
    }

    private static func refusal(_ edit: CardEdit, in text: String) -> CardStoreError {
        let card = CardParser.parse(text, id: "")
        let open = card.openSteps.map(\.title)
        switch edit {
        case .addStep(title: let title, owner: _), .mergeStep(newTitle: let title, into: _),
             .replaceStep(drop: _, add: let title, owner: _), .reopenStep(drop: _, reopen: let title):
            return open.contains(CardSyntax.oneLine(title)) ? .duplicateTitle : .notFound
        case .toggleStep(title: let title), .moveStep(title: let title, toOpenIndex: _),
             .setStepOwner(title: let title, _), .setStepNote(title: let title, _), .setStepLink(title: let title, _):
            return card.steps.contains { $0.title == title } ? .unchanged : .notFound
        case .setPinned(url: let url, _), .replacePins(drop: _, pin: let url):
            return card.links.contains { $0.url == url } ? .unchanged : .notFound
        case .changePrice(service: let name, _, from: _), .setStart(service: let name, _), .stopService(service: let name, _):
            return card.services.contains { $0.name == name } ? .unchanged : .notFound
        case .setNotes, .setLinkOrder, .setShared:
            return .unchanged
        case .addLink:
            return .duplicateLink
        case .dropStep, .addService:
            return .notFound
        }
    }

    /// Shows a card's new text at once; a read that started before the write is dropped.
    private func publish(_ text: String, for cardID: String) {
        generation += 1
        hashes[cardID] = ViewState.hash(text)
        changed[cardID] = Date()
        let card = CardParser.parse(text, id: cardID)
        if cardID == OrbitFiles.sharedID {
            shared = card
        } else {
            cards = (cards.filter { $0.id != cardID } + [card]).sorted(by: Self.order)
        }
    }

    // MARK: Bills

    /// Adds one line to `costs/<cardID>.log`, creating the folder and file when needed.
    public func logBill(_ cardID: String, _ bill: Bill) throws {
        guard BillLog.isValidKey(bill.key) else { throw CardStoreError.invalidBillKey }
        let url = BillLog.url(folder: folder, cardID: cardID)
        let change = try CoordinatedFile.update(url, createMissing: true) { BillLog.appending(bill, to: $0) }
        publishBills(change.after, for: cardID)
    }

    /// The same as `logBill`, with the coordinated read and write off the main actor.
    public func writeBill(_ cardID: String, _ bill: Bill) async throws {
        guard BillLog.isValidKey(bill.key) else { throw CardStoreError.invalidBillKey }
        let change = try await Self.append(bill, to: BillLog.url(folder: folder, cardID: cardID))
        publishBills(change.after, for: cardID)
    }

    @concurrent
    private nonisolated static func append(_ bill: Bill, to url: URL) async throws -> CoordinatedFile.Change {
        try CoordinatedFile.update(url, createMissing: true) { BillLog.appending(bill, to: $0) }
    }

    /// Renames a service and the bills logged under its name; when either file can't be written, both stay as
    /// they were. A shared service keeps its id, which its bills and the cards using it go by.
    /// Throws `ServiceRename.Problem` when the name can't be used.
    public func renameService(_ cardID: String, from old: String, to name: String) async throws {
        let new = ServiceRename.cleaned(name)
        guard new != old else { throw CardStoreError.unchanged }
        let log = cardID == OrbitFiles.sharedID ? nil : BillLog.url(folder: folder, cardID: cardID)
        let written = try await Self.rename(old, to: new, card: fileURL(cardID), log: log)
        rememberOwnWrite(cardID, written.card)
        publish(written.card.after, for: cardID)
        if let bills = written.bills {
            publishBills(bills, for: cardID)
        } else {
            reload()
        }
    }

    @concurrent
    private nonisolated static func rename(_ old: String, to new: String, card: URL, log: URL?) async throws -> ServiceRename.Written {
        try ServiceRename.write(old, to: new, card: card, log: log)
    }

    private func publishBills(_ text: String, for cardID: String) {
        generation += 1
        let parsed = BillLog.parse(text)
        bills[cardID] = parsed.isEmpty ? nil : parsed
        reload()
    }

    // MARK: Updated and since you looked

    public func markOpened(_ cardID: String, at date: Date = Date()) {
        guard let hash = hashes[cardID] else { return }
        state.setOpened(cardID, hash: hash, date: date)
        opened[cardID] = date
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
