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
    var editError: String?
    /// The ⌘K palette, drawn over whatever page is open.
    var paletteShown = false
    private(set) var repos: [String: RepoInfo] = [:]
    /// Snapshot runs draw popovers inline and never mark a card opened.
    let isSnapshot: Bool
    /// Orbit's own settings: action approvals. Seed runs use their own suite.
    let defaults: UserDefaults
    /// One runner per card, kept here so a run goes on while another page is open.
    private var runners: [String: CommandRunner] = [:]

    init(store: CardStore, defaults: UserDefaults, route: Route = .overview, isSnapshot: Bool = false) {
        self.store = store
        self.defaults = defaults
        self.route = route
        self.isSnapshot = isSnapshot
    }

    var cards: [Card] { store.cards }

    func card(_ id: String) -> Card? { store.card(id) }

    /// The store may read the folder in the background; wait up to 3 s for the first cards.
    func waitForCards() async {
        for _ in 0..<60 where store.cards.isEmpty {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    // MARK: Repo figures

    func loadRepos() async {
        for card in store.cards {
            guard let repo = card.repo else { continue }
            repos[card.id] = await RepoInfo.read(repo: repo)
        }
    }

    func repo(_ cardID: String) -> RepoInfo? { repos[cardID] }

    func isOutdated(_ card: Card) -> Bool {
        repos[card.id].map { OrbitCore.isOutdated(card: card, repo: $0) } ?? false
    }

    func installs(_ card: Card) -> [String: DeviceInstall] {
        InstallLog.latest(folder: store.folder, cardID: card.id, devices: card.devices)
    }

    func cost(_ card: Card) -> AppCost {
        Costs.app(card, shared: store.shared, all: store.cards)
    }

    var total: (perMonth: Decimal, missing: Int, perApp: [(Card, AppCost)], shared: [CostItem]) {
        Costs.total(all: store.cards, shared: store.shared)
    }

    // MARK: Edits

    @discardableResult
    func edit(_ cardID: String, _ edit: CardEdit) -> Bool {
        do {
            try store.edit(cardID, edit)
            return true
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

    /// Adds a step, or opens the cap sheet when the card already has 8 open steps.
    func addStep(_ cardID: String, title: String, owner: Owner) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let card = card(cardID) else { return }
        // Checked before the cap sheet: its Drop would delete a step and then fail to add this one.
        if card.openSteps.contains(where: { $0.title == trimmed }) {
            editError = "There is already an open step with that name."
            return
        }
        if card.openSteps.count >= Card.maxOpenSteps {
            pendingOwner = owner
            panel = .cap(trimmed)
            return
        }
        guard edit(cardID, .addStep(title: trimmed, owner: owner)) else { return }
        draft = ""
    }

    enum CapChoice {
        case drop(String)
        case merge(into: String)
    }

    /// Drop deletes the chosen step and adds the new one; merge only adds the new title as a note
    /// line under the chosen step, so the open count stays at the cap.
    func resolveCap(_ cardID: String, newTitle: String, choice: CapChoice) {
        let saved = switch choice {
        case .drop(let title):
            edit(cardID, .dropStep(title: title)) && edit(cardID, .addStep(title: newTitle, owner: pendingOwner))
        case .merge(let into):
            edit(cardID, .mergeStep(newTitle: newTitle, into: into))
        }
        if saved { draft = "" }
        panel = nil
    }

    /// The pinned link that loses its pin when one more is pinned: the last of the six shown.
    func pinLosing(_ card: Card) -> CardLink? {
        card.links.filter(\.pinned).count >= Card.maxPinnedLinks ? card.pinnedLinks.last : nil
    }

    func addLink(_ cardID: String, _ link: CardLink) {
        guard let card = card(cardID) else { return }
        if link.pinned, let losing = pinLosing(card) {
            guard edit(cardID, .setPinned(url: losing.url, false)) else { return }
        }
        guard edit(cardID, .addLink(link)) else { return }
        draft = ""
        panel = nil
    }

    // MARK: Actions

    func runner(_ cardID: String) -> CommandRunner {
        if let runner = runners[cardID] { return runner }
        let runner = CommandRunner()
        runners[cardID] = runner
        return runner
    }

    /// Runs an approved action at once; anything else opens the approval sheet first.
    func requestRun(_ cardID: String, _ action: CardAction) {
        guard let card = card(cardID), !runner(cardID).isRunning else { return }
        if ActionApproval.isApproved(cardID: cardID, action: action, defaults: defaults) {
            start(card, action)
        } else {
            panel = .approve(action.id)
        }
    }

    /// The OK in the approval sheet: remembers this exact command text, then runs it.
    func approveAndRun(_ cardID: String, _ action: CardAction) {
        panel = nil
        guard let card = card(cardID) else { return }
        ActionApproval.approve(cardID: cardID, action: action, defaults: defaults)
        start(card, action)
    }

    private func start(_ card: Card, _ action: CardAction) {
        guard let repo = card.repo else {
            editError = "This app has no repo folder, so its actions can't run."
            return
        }
        runner(card.id).run(action, repo: repo)
    }

    func setPinned(_ cardID: String, url: URL, _ pinned: Bool) {
        guard let card = card(cardID), card.links.first(where: { $0.url == url })?.pinned != pinned else { return }
        if pinned, let losing = pinLosing(card) {
            guard edit(cardID, .setPinned(url: losing.url, false)) else { return }
        }
        edit(cardID, .setPinned(url: url, pinned))
    }
}
