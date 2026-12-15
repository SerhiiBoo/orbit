import Foundation
import OrbitCore

@MainActor
enum AppSetup {
    static let cardsFolder = FileManager.default.homeDirectoryForCurrentUser.appending(path: "brain/cards")
    static let mediaFolder = FileManager.default.homeDirectoryForCurrentUser.appending(path: "brain/media")
    /// A fresh seed copy gets its "updated" marks set once the cards are in.
    private static var stageSeed = false

    /// The model for this launch: the vault's cards, or with `-seed` a scratch copy of the sample cards.
    static func makeModel() -> AppModel {
        let options = LaunchOptions.current
        var folder = cardsFolder
        var defaults = UserDefaults.standard
        var media = mediaFolder
        #if DEBUG
        if options.seed {
            // Never fall back to the real cards when the seed copy fails.
            guard let seed = SeedFolder.prepare(options) else { exit(1) }
            folder = seed.folder
            media = SeedMedia.prepare()
            defaults = seed.defaults
            stageSeed = seed.fresh
            // Seed defaults only, so a Debug run never changes the real pins.
            if let pin = options.pin { defaults.set([pin], forKey: AppModel.pinsKey) }
        }
        #endif
        let store = CardStore(folder: folder, defaults: defaults)
        let route = options.route.flatMap(Route.init(launch:)) ?? .overview
        // `-route palette` is the Overview with the palette open over it.
        // Seed runs keep their sample keys under their own prefix and never reach a real project.
        let model = AppModel(
            store: store, defaults: defaults, mediaRoot: media, route: route == .palette ? .overview : route,
            isSnapshot: options.snapshotPath != nil,
            keyVault: KeyVault(prefix: options.seed ? KeysCenter.seedPrefix : "orbit"), keysOnline: !options.seed
        )
        model.paletteShown = route == .palette
        return model
    }

    /// Runs once the window is up: waits for the first read of the folder, then reads the repos.
    static func prepare(_ model: AppModel) async {
        await model.waitForCards()
        #if DEBUG
        if stageSeed {
            stageSeed = false
            await SeedFolder.stage(model.store)
        }
        let options = LaunchOptions.current
        if let launch = options.route {
            let steps = model.route.cardID.flatMap(model.card)?.openSteps.map(\.title) ?? []
            model.panel = Panel(launch: launch, openSteps: steps)
            model.draft = options.draft ?? ""
        }
        if options.demoRunning, let card = model.route.cardID.flatMap(model.card), let action = card.actions.first {
            model.runner(card.id).showDemo(
                action, folder: card.repo ?? "",
                state: .running(lastLine: "Archiving · 3 of 5"),
                output: "Building 0.102.1 (233)\nArchiving · 3 of 5\n"
            )
        }
        #endif
        await model.keys.loadAll(model.cards)
        await model.loadRepos()
    }
}
