#if DEBUG
import Foundation
import OrbitCore

/// Store, cost, install log and repo checks for `-roundtrip`, on a scratch copy of the seed cards.
@MainActor
extension RoundTrip {
    static let storeFolder = URL(filePath: "/private/tmp/claude-501/orbit-store")
    static let defaultsSuite = "app.orbit.mac.roundtrip"
    private static let outsideLink = "- [Outside link](https://example.com/outside)"

    static func checkStore(seed: URL) -> Bool {
        print("== CardStore on a copy of the seed cards in \(storeFolder.path())")
        let fileManager = FileManager.default
        do {
            if fileManager.fileExists(atPath: storeFolder.path()) { try fileManager.removeItem(at: storeFolder) }
            try fileManager.copyItem(at: seed, to: storeFolder)
            // Neither of these may load as a card.
            try read(seed.appending(path: "vivi.md")).write(to: storeFolder.appending(path: "vivi 2.md"), atomically: true, encoding: .utf8)
            try "# A loose note\n\nNo frontmatter name here.\n".write(to: storeFolder.appending(path: "loose-note.md"), atomically: true, encoding: .utf8)
        } catch {
            print("FAIL could not set up the store copy: \(error.localizedDescription)")
            return false
        }
        guard let defaults = UserDefaults(suiteName: defaultsSuite) else {
            print("FAIL no defaults suite")
            return false
        }
        defaults.removePersistentDomain(forName: defaultsSuite)

        let store = CardStore(folder: storeFolder, defaults: defaults)
        waitLoaded(store)
        var ok = true
        func check(_ passed: Bool, _ label: String) {
            ok = ok && passed
            print("\(passed ? "OK" : "FAIL") \(label)")
        }
        let ids = store.cards.map(\.id)
        print("   cards: \(ids.joined(separator: ", ")); shared: \(store.shared?.name ?? "none")")
        check(!ids.contains("vivi 2") && !ids.contains("loose-note"), "'vivi 2.md' and a note without name: are not cards")
        check(ids.count == 9 && store.shared != nil, "9 cards + shared loaded")

        store.markOpened("vivi")
        check(!store.isUpdated("vivi"), "isUpdated(vivi) false right after markOpened")
        do {
            try store.edit("vivi", .toggleStep(title: "Personal-data reductions (server migration + app build)"))
        } catch {
            check(false, "toggleStep write: \(error.localizedDescription)")
        }
        check(!store.isUpdated("vivi"), "isUpdated(vivi) false after Orbit's own write")
        // Let the events from Orbit's own write pass first, so only the outside write can cause the next reload.
        RunLoop.main.run(until: Date().addingTimeInterval(1))

        writeOutsideLink(store.fileURL("vivi"))
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        let seen = store.card("vivi")?.links.contains { $0.url.absoluteString == "https://example.com/outside" } ?? false
        check(seen, "reload on its own: outside link in cards before any Orbit edit")
        check(store.isUpdated("vivi"), "isUpdated(vivi) true after the outside write")
        store.markOpened("vivi")
        check(!store.isUpdated("vivi"), "isUpdated(vivi) false right after markOpened")

        do {
            try store.edit("vivi", .changePrice(service: "Supabase", .monthly(30), from: month("2026-05")))
        } catch {
            check(false, "changePrice write:\(error.localizedDescription)")
        }
        let final = read(store.fileURL("vivi"))
        check(final.contains(outsideLink), "final file keeps the outside link")
        check(final.contains("- [x] Personal-data reductions"), "final file keeps the toggleStep edit")
        check(final.contains("$0 to 2026-05 · $30/mo"), "final file has the changePrice edit")
        print("   sinceLooked(vivi): \(store.sinceLooked("vivi").map(\.text))")
        print("--- final vivi.md")
        print(final, terminator: "")
        print("--- end")
        return ok
    }

    /// Rewrites the file in place, not atomically, as Obsidian does.
    private static func writeOutsideLink(_ url: URL) {
        let text = read(url)
        guard let range = text.range(of: "\n\n## Accounts") else {
            print("FAIL no ## Accounts in vivi.md")
            return
        }
        let changed = text.replacingCharacters(in: range, with: "\n" + outsideLink + "\n\n## Accounts")
        do {
            let handle = try FileHandle(forWritingTo: url)
            try handle.truncate(atOffset: 0)
            try handle.write(contentsOf: Data(changed.utf8))
            try handle.close()
        } catch {
            print("FAIL outside write: \(error.localizedDescription)")
        }
    }

    static func checkCosts(seed: URL) -> Bool {
        print("== Costs on the seed cards")
        guard let defaults = UserDefaults(suiteName: defaultsSuite) else { return false }
        let store = CardStore(folder: seed, defaults: defaults)
        waitLoaded(store)
        guard let vivi = store.card("vivi") else {
            print("FAIL no vivi card")
            return false
        }
        let users = store.cards.filter { $0.shared.contains("apple-developer") }.map(\.id)
        print("   apple-developer listed by \(users.count): \(users.joined(separator: ", "))")
        let cost = Costs.app(vivi, shared: store.shared, all: store.cards)
        for item in cost.own { print("   own   \(item.name) \(money(item.perMonth))") }
        for item in cost.shares { print("   share \(item.name) \(money(item.perMonth)) (\(item.note ?? "-"))") }
        print("   Vivi per month \(money(cost.perMonth)), \(cost.missing) without price")
        let total = Costs.total(all: store.cards, shared: store.shared)
        print("   Total per month \(money(total.perMonth)), \(total.missing) without price")
        let share = cost.shares.first { $0.name == "Apple Developer Program" }
        // $99/yr shared + Claude $100/mo + Supabase $25/mo + domain $8/yr; Expo EAS is stopped.
        let ok = share?.perMonth == Decimal(string: "1.65") && Money.text(total.perMonth) == "$133.92"
        print(ok ? "OK Vivi share Apple Developer Program $1.65, total $133.92" : "FAIL cost numbers")
        let installs = InstallLog.latest(folder: seed, cardID: "vivi", devices: vivi.devices)
        for device in vivi.devices {
            let line = installs[device].map { "\($0.version) (\($0.build)) \($0.channel) \($0.date.formatted(.iso8601))" } ?? "–"
            print("   install \(device): \(line)")
        }
        return ok
    }

    static func checkRepoInfo() -> Bool {
        print("== RepoInfo")
        var ok = true
        let notGit = storeFolder.path()
        let noProject = "~/code/Workspace/AI-projects/invoice-tracker-desktop"
        for repo in ["/nonexistent", notGit, noProject, "~/code/Workspace/AI-projects/Vivi"] {
            let start = Date()
            let box = ResultBox()
            Task { box.info = await RepoInfo.read(repo: repo) }
            while box.info == nil, Date().timeIntervalSince(start) < 10 {
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            }
            let seconds = String(format: "%.2f", Date().timeIntervalSince(start))
            guard let info = box.info else {
                ok = false
                print("FAIL \(repo): no answer in 10 s")
                continue
            }
            let commit = info.lastCommit.map { $0.formatted(.iso8601) } ?? "nil"
            print("   \(repo): lastCommit \(commit), version \(info.version ?? "nil"), build \(info.build ?? "nil") (\(seconds) s)")
            if repo == "/nonexistent" || repo == notGit {
                ok = ok && info == RepoInfo()
            } else if repo == noProject {
                ok = ok && info.lastCommit != nil && info.version == nil && info.build == nil
            } else {
                ok = ok && info.lastCommit != nil && info.version != nil
            }
        }
        print(ok ? "OK RepoInfo: all nil for /nonexistent and a non-git folder, no version without project.yml, date and version for Vivi" : "FAIL RepoInfo")
        return ok
    }

    private static func money(_ value: Decimal?) -> String {
        value.map { "$" + NSDecimalNumber(decimal: $0).stringValue } ?? "set price"
    }
}

@MainActor
private final class ResultBox {
    var info: RepoInfo?
}
#endif
