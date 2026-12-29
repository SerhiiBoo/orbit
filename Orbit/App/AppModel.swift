import Foundation
import Observation
import OrbitCore

/// App-wide state: the card store, the current page, the open panel and the repo figures.
/// Every edit goes through here, so the cap rules live in one place.
@MainActor
@Observable
final class AppModel {
    let store: CardStore
    var route: Route
    var panel: Panel?
    /// Text typed in the add-step or add-link field.
    var draft = ""
    /// Owner picked for a step that waits on the cap sheet.
    var pendingOwner: Owner = .you
    /// The cap sheet is open for a done step being reopened, not for a new step.
    var capReopens = false
    var editError: String?
    /// The ⌘K palette, drawn over whatever page is open.
    var paletteShown = false
    private(set) var repos: [String: RepoInfo] = [:]
    /// The `repo:` path each entry in `repos` was read from.
    @ObservationIgnored private var repoPaths: [String: String] = [:]
    @ObservationIgnored private var refreshing = false
    /// Snapshot runs draw popovers inline and never mark a card opened.
    let isSnapshot: Bool
    /// Orbit's own settings: action approvals. Seed runs use their own suite.
    let defaults: UserDefaults
    /// One runner per card, kept here so a run goes on while another page is open.
    private var runners: [String: CommandRunner] = [:]
    /// Card ids kept on top, in the order they were pinned. Serhii's view choice, never written to cards.
    private(set) var pins: [String]
    /// Card ids in the order Serhii arranged the sidebar by dragging. New apps join at the end.
    private(set) var sidebarOrder: [String]

    static let notesChanged = "Notes changed in another app — reopen to edit"
    static let pinsKey = "orbit.pins"
    static let sidebarOrderKey = "orbit.sidebarOrder"

    /// Holds `<card id>/<category>/<image>`; next to the cards folder.
    let mediaRoot: URL
    /// Bumped when media may have changed (added here, or by an agent while Orbit was in the back).
    var mediaVersion = 0
    /// A media window to open or point at an image; RootView opens the window, the window takes it.
    var mediaRequest: MediaRequest?
    /// Each app's keys from its repo's `secrets.yml`.
    let keys: KeysCenter

    init(
        store: CardStore, defaults: UserDefaults, mediaRoot: URL, route: Route = .overview, isSnapshot: Bool = false,
        keyVault: KeyVault = KeyVault(), keysOnline: Bool = true
    ) {
        self.store = store
        self.keys = KeysCenter(vault: keyVault, online: keysOnline, defaults: defaults, cards: store.folder)
        self.mediaRoot = mediaRoot
        self.defaults = defaults
        self.route = route
        self.isSnapshot = isSnapshot
        self.pins = defaults.stringArray(forKey: Self.pinsKey) ?? []
        self.sidebarOrder = defaults.stringArray(forKey: Self.sidebarOrderKey) ?? []
        store.onLoad = { [weak self] in
            self?.refreshHistories()
            Task { await self?.loadRepos() }
        }
    }

    var cards: [Card] { store.cards }

    func card(_ id: String) -> Card? { store.card(id) }

    func setPins(_ ids: [String]) {
        pins = ids
        defaults.set(ids, forKey: Self.pinsKey)
    }

    func setSidebarOrder(_ ids: [String]) {
        sidebarOrder = ids
        defaults.set(ids, forKey: Self.sidebarOrderKey)
    }

    /// Waits for the store's first read of the folder.
    func waitForCards() async {
        if !store.isLoaded { await store.load() }
    }

    // MARK: Repo figures

    /// Reads the repos of new cards and of cards whose `repo:` changed; drops removed cards.
    func loadRepos() async {
        let wanted = Dictionary(store.cards.compactMap { card in card.repo.map { (card.id, $0) } }, uniquingKeysWith: { first, _ in first })
        for id in repos.keys where wanted[id] == nil {
            repos[id] = nil
            repoPaths[id] = nil
        }
        for (id, repo) in wanted where repoPaths[id] != repo {
            repoPaths[id] = repo
            let info = await RepoInfo.read(repo: repo)
            // A newer read may have changed the path while this one ran.
            if repoPaths[id] == repo { repos[id] = info }
        }
        refreshHistories()
    }

    /// Reads every repo again: git state changes outside Orbit (commits, ships), so this runs
    /// when Orbit comes to the front, when an action ends and when the menu bar panel opens.
    func refreshRepos() async {
        if Month.current() != historyMonth { refreshHistories() }
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        let before = commits
        for (id, path) in repoPaths {
            let info = await RepoInfo.read(repo: path)
            if repoPaths[id] == path, repos[id] != info { repos[id] = info }
        }
        if commits != before { refreshHistories() }
        // Agents may have added keys to a secrets.yml meanwhile.
        await keys.loadAll(cards)
    }

    func repo(_ cardID: String) -> RepoInfo? { repos[cardID] }

    /// Each card's commits per month, for shared services split by work. Empty until the repos are read.
    private var commits: WorkCommits {
        repos.compactMapValues(\.commits)
    }

    func isOutdated(_ card: Card) -> Bool {
        repos[card.id].map { OrbitCore.isOutdated(card: card, repo: $0) } ?? false
    }

    func installs(_ card: Card) -> [String: DeviceInstall] {
        store.installs[card.id] ?? [:]
    }

    func cost(_ card: Card) -> AppCost {
        Costs.app(card, shared: store.shared, all: store.cards, commits: commits)
    }

    var total: (perMonth: Decimal, missing: Int, perApp: [(Card, AppCost)], shared: [CostItem]) {
        Costs.total(all: store.cards, shared: store.shared, commits: commits)
    }

    /// Month costs, worked out once per store read or write: a page reads them many times per draw.
    /// The cache holds through `historyMonth`; a new month refreshes it when Orbit comes to the front.
    private var historyByCard: [String: AppHistory] = [:]
    private var cachedSharedHistory: AppHistory?
    private var historyMonth = Month.current()

    func history(_ card: Card) -> AppHistory {
        let now = Month.current()
        if now == historyMonth, let cached = historyByCard[card.id] { return cached }
        return CostHistory.app(card, shared: store.shared, all: store.cards, bills: store.bills, through: now, commits: commits)
    }

    var sharedHistory: AppHistory {
        let now = Month.current()
        if now == historyMonth, let cached = cachedSharedHistory { return cached }
        return CostHistory.shared(store.shared, all: store.cards, bills: store.bills, through: now)
    }

    /// Apps that spent anything, in card order.
    var histories: [AppHistory] {
        store.cards.map(history).filter { $0.total != 0 }
    }

    private func refreshHistories() {
        let through = Month.current()
        historyMonth = through
        historyByCard = Dictionary(store.cards.map { card in
            (card.id, CostHistory.app(card, shared: store.shared, all: store.cards, bills: store.bills, through: through, commits: commits))
        }, uniquingKeysWith: { first, _ in first })
        cachedSharedHistory = CostHistory.shared(store.shared, all: store.cards, bills: store.bills, through: through)
    }

    /// Adds a bill line off the main actor; a failed write shows a plain reason.
    @discardableResult
    func logBill(_ cardID: String, _ bill: Bill) async -> Bool {
        do {
            try await store.writeBill(cardID, bill)
            refreshHistories()
            return true
        } catch CardStoreError.invalidBillKey {
            editError = "This service name can't be used for a bill. Rename the service and try again."
        } catch {
            editError = "Orbit couldn't save this bill. Check the cards folder is reachable and try again."
        }
        return false
    }

    /// Renames a service with its bills. The same name again is a quiet no-op.
    func renameService(_ cardID: String, from old: String, to name: String) async {
        do {
            try await store.renameService(cardID, from: old, to: name)
            refreshHistories()
        } catch CardStoreError.unchanged {
            return
        } catch let problem as ServiceRename.Problem {
            editError = problem.words(old: old, new: ServiceRename.cleaned(name))
        } catch {
            editError = "Orbit couldn't rename this service, so nothing was changed: \(error.localizedDescription)"
        }
    }

    // MARK: Edits

    /// Writes one edit off the main actor. An edit that finds the value already there is a quiet no-op.
    @discardableResult
    func edit(_ cardID: String, _ edit: CardEdit) async -> Bool {
        do {
            try await store.write(cardID, edit)
            refreshHistories()
            return true
        } catch CardStoreError.unchanged {
            return false
        } catch CardStoreError.duplicateTitle {
            editError = "There is already an open step with that name."
        } catch CardStoreError.notFound {
            // Someone else changed the card a moment ago; the reload shows what is there now.
            editError = "The card changed before this could be saved. Look again and retry."
        } catch {
            editError = "Orbit couldn't save this change: \(error.localizedDescription)"
        }
        return false
    }

    /// Adds a step, or opens the cap sheet when the card already has 12 open steps.
    func addStep(_ cardID: String, title: String, owner: Owner) async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let card = card(cardID) else { return }
        // Checked before the cap sheet, so it never offers a drop for a step that can't be added.
        if card.openSteps.contains(where: { $0.title == trimmed }) {
            editError = "There is already an open step with that name."
            return
        }
        if card.openSteps.count >= Card.maxOpenSteps {
            pendingOwner = owner
            capReopens = false
            panel = .cap(trimmed)
            return
        }
        guard await edit(cardID, .addStep(title: trimmed, owner: owner)) else { return }
        draft = ""
    }

    /// Ticks an open step, or reopens a done one; a reopen past 12 open steps opens the cap sheet.
    func toggleStep(_ cardID: String, title: String) async {
        guard let card = card(cardID) else { return }
        let isOpen = card.openSteps.contains { $0.title == title }
        if !isOpen, card.doneSteps.contains(where: { $0.title == title }), card.openSteps.count >= Card.maxOpenSteps {
            capReopens = true
            panel = .cap(title)
            return
        }
        await edit(cardID, .toggleStep(title: title))
    }

    enum CapChoice {
        case drop(String)
        case merge(into: String)
    }

    /// Drop deletes the chosen step and adds (or reopens) the other in one write; merge only adds the
    /// new title as a note line under the chosen step, so the open count stays at the cap.
    func resolveCap(_ cardID: String, newTitle: String, choice: CapChoice) async {
        let reopening = capReopens
        let change: CardEdit = switch choice {
        case .drop(let title) where reopening: .reopenStep(drop: title, reopen: newTitle)
        case .drop(let title): .replaceStep(drop: title, add: newTitle, owner: pendingOwner)
        case .merge(let into): .mergeStep(newTitle: newTitle, into: into)
        }
        panel = nil
        capReopens = false
        if await edit(cardID, change), !reopening { draft = "" }
    }

    /// Where the cap sheet goes back to when it closes without a choice.
    func closeCap() {
        panel = capReopens ? nil : .addStep
        capReopens = false
    }

    /// The pinned link that loses its pin when one more is pinned: the last of the six shown.
    func pinLosing(_ card: Card) -> CardLink? {
        card.links.filter(\.pinned).count >= Card.maxPinnedLinks ? card.pinnedLinks.last : nil
    }

    /// The pins a link pinned from its menu replaces: the sixth, and any past it on a card written with more,
    /// or the new pin would not be among the six shown.
    func pinsLosing(_ card: Card) -> [CardLink] {
        Array(card.links.filter(\.pinned).dropFirst(Card.maxPinnedLinks - 1))
    }

    func addLink(_ cardID: String, _ link: CardLink) async {
        guard let card = card(cardID) else { return }
        if link.pinned, let losing = pinLosing(card) {
            guard await edit(cardID, .setPinned(url: losing.url, false)) else { return }
        }
        guard await edit(cardID, .addLink(link)) else { return }
        draft = ""
        panel = nil
    }

    /// Saves the notes editor, unless the notes changed in another app while it was open.
    func saveNotes(_ cardID: String, opened: [String], lines: [String]) async {
        guard let current = card(cardID)?.notes, lines != current else { return }
        guard current == opened else {
            editError = Self.notesChanged
            return
        }
        await edit(cardID, .setNotes(lines))
    }

    // MARK: Actions

    func runner(_ cardID: String) -> CommandRunner {
        if let runner = runners[cardID] { return runner }
        let runner = CommandRunner()
        // A deploy action usually commits, merges or pushes.
        runner.onEnd = { [weak self] in
            Task { await self?.refreshRepos() }
        }
        runners[cardID] = runner
        return runner
    }

    /// Runs an action approved with this command text in this folder at once; anything else
    /// opens the approval sheet first.
    func requestRun(_ cardID: String, _ action: CardAction) {
        guard let card = card(cardID), !runner(cardID).isRunning else { return }
        if ActionApproval.isApproved(cardID: cardID, action: action, repo: card.repo, defaults: defaults) {
            start(card, action)
        } else {
            panel = .approve(action.id)
        }
    }

    /// The OK in the approval sheet: remembers this exact command text and folder, then runs it.
    func approveAndRun(_ cardID: String, _ action: CardAction) {
        panel = nil
        guard let card = card(cardID) else { return }
        guard let repo = card.repo else {
            editError = "This app has no repo folder, so its actions can't run."
            return
        }
        ActionApproval.approve(cardID: cardID, action: action, repo: repo, defaults: defaults)
        start(card, action)
    }

    private func start(_ card: Card, _ action: CardAction) {
        guard let repo = card.repo else {
            editError = "This app has no repo folder, so its actions can't run."
            return
        }
        runner(card.id).run(action, repo: ActionApproval.folder(repo))
    }

    func setPinned(_ cardID: String, url: URL, _ pinned: Bool) async {
        guard let card = card(cardID) else { return }
        let losing = pinned ? pinsLosing(card).map(\.url) : []
        await edit(cardID, losing.isEmpty ? .setPinned(url: url, pinned) : .replacePins(drop: losing, pin: url))
    }
}
