#if DEBUG
import Foundation
import OrbitCore

/// Renaming a service with its bills, pinning past the cap, and a card with an old `note:` line.
@MainActor
extension RoundTrip {
    private static let renameFolder = URL(filePath: "/private/tmp/claude-501/orbit-rename")
    private static let cardHead = "---\r\nname: Shop\r\nnote: projects/shop.md\r\nshared: [apple]\r\n---\r\n\r\n## Services\r\n"
    /// Spacing and part order a rewrite of the whole line would tidy up.
    private static let supabaseRest = " ·  db, not Supabase EU · stopped 2026-09 · from 2025-10 · $0 to 2026-05 · $25/mo"
    private static let cardTail = "- Resend · Supabase mails · $0\r\n- Twin · a · $1/mo\r\n- Twin · b · $2/mo\r\n- Bare\r\n\r\n## Ideas\r\n- Supabase stays"
    private static let sharedText = "---\nname: Shared\n---\n\n## Services\n- `apple` apple · `apple` team · from 2026-03 · $99/yr\n- `cf` Cloudflare · sites · ?\n"
    private static let logText = "2026-07\tSupabase\t31.40\r\nnot a bill Supabase\r\n2026-08\tSupabase\t$2\r\n2026-08\tSentry\t6\r\n2026-09\tOld name\t4"

    static func checkRename() -> Bool {
        print("== Rename a service with its bills in \(renameFolder.path())")
        let checks = Checks()
        guard let store = renameStore() else { return false }
        checkRenameRefused(store, checks)
        checkRenameCard(store, checks)
        checkRenameShared(store, checks)
        checkRenameFailedWrites(checks)
        checkPinSwap(checks)
        checkNoteLine(checks)
        return checks.ok
    }

    /// Runs a rename to its end; nil when it worked.
    static func rename(_ store: CardStore, _ id: String, from old: String, to new: String) -> Error? {
        let box = RenameBox()
        Snapshot.pump(timeout: 10) {
            do {
                try await store.renameService(id, from: old, to: new)
            } catch {
                box.error = error
            }
            box.done = true
        }
        return box.done ? box.error : CocoaError(.userCancelled)
    }

    private static var cardURL: URL { renameFolder.appending(path: "shop.md") }
    private static var sharedURL: URL { renameFolder.appending(path: "shared.md") }
    private static var costsURL: URL { renameFolder.appending(path: "costs") }
    private static var logURL: URL { costsURL.appending(path: "shop.log") }
    private static var sharedLogURL: URL { costsURL.appending(path: "shared.log") }
    private static func cardText(_ name: String) -> String { cardHead + "- " + name + supabaseRest + "\r\n" + cardTail }

    private static func renameStore() -> CardStore? {
        let files = FileManager.default
        do {
            if files.fileExists(atPath: renameFolder.path()) { try files.removeItem(at: renameFolder) }
            try files.createDirectory(at: costsURL, withIntermediateDirectories: true)
            try cardText("Supabase").write(to: cardURL, atomically: true, encoding: .utf8)
            try sharedText.write(to: sharedURL, atomically: true, encoding: .utf8)
            try logText.write(to: logURL, atomically: true, encoding: .utf8)
            try "2026-03\tapple\t99\n".write(to: sharedLogURL, atomically: true, encoding: .utf8)
        } catch {
            print("FAIL could not set up \(renameFolder.path()): \(error.localizedDescription)")
            return nil
        }
        guard let defaults = UserDefaults(suiteName: defaultsSuite) else { return nil }
        defaults.removePersistentDomain(forName: defaultsSuite)
        let store = CardStore(folder: renameFolder, defaults: defaults)
        waitLoaded(store)
        return store
    }

    private static func checkRenameRefused(_ store: CardStore, _ checks: Checks) {
        let refused: [(String, String, String, ServiceRename.Problem)] = [
            ("shop", "Supabase", " \n\t ", .empty), ("shop", "Supabase", "Supa · base", .unusable),
            ("shop", "Supabase", "Supabase ·", .unusable), ("shop", "Supabase", "`id` Supabase", .unusable),
            ("shop", "Supabase", "Supa\t·\tbase", .unusable),
            ("shop", "Supabase", "Resend", .taken), ("shop", "Supabase", " resend ", .taken),
            ("shop", "Supabase", "Sentry", .bothBilled), ("shop", "Twin", "Triplet", .twice),
            ("shop", "Gone", "Anything", .notFound), ("shared", "Cloudflare", "Apple", .taken),
        ]
        for (id, old, new, problem) in refused {
            let error = rename(store, id, from: old, to: new)
            checks.check(41, error as? ServiceRename.Problem == problem, "\(id): \(old) → \(new.debugDescription) refused as \(problem)")
        }
        checks.check(41, rename(store, "shop", from: "Supabase", to: " Supabase ") as? CardStoreError == .unchanged, "the same name changes nothing")
        checks.check(41, read(cardURL) == cardText("Supabase") && read(logURL) == logText && read(sharedURL) == sharedText,
                     "no refused rename wrote anything")
    }

    private static func checkRenameCard(_ store: CardStore, _ checks: Checks) {
        guard let before = store.card("shop") else {
            checks.check(42, false, "shop card loaded")
            return
        }
        let through = month("2026-12")
        let spent = CostHistory.app(before, shared: store.shared, all: store.cards, bills: store.bills, through: through)
        store.markOpened("shop")
        let error = rename(store, "shop", from: "Supabase", to: "  Supabase\nEU 🐘 ")
        let billed = logText.replacingOccurrences(of: "\tSupabase\t", with: "\tSupabase EU 🐘\t")
        checks.check(42, error == nil && read(cardURL) == cardText("Supabase EU 🐘"), "only the name on the service line changed, CRLF and spacing kept")
        checks.check(42, read(logURL) == billed, "only the Supabase bill lines changed")
        checks.check(42, store.bills["shop"]?.map(\.key) == ["Supabase EU 🐘", "Supabase EU 🐘", "Sentry", "Old name"]
                     && store.card("shop")?.services.first?.name == "Supabase EU 🐘", "card and bills in the store right after")
        checks.check(42, !store.isUpdated("shop"), "his own rename doesn't show updated")
        if let card = store.card("shop") {
            let after = CostHistory.app(card, shared: store.shared, all: store.cards, bills: store.bills, through: through)
            checks.check(42, after.months == spent.months && after.services.map(\.total) == spent.services.map(\.total)
                         && after.services.filter(\.billsOnly).count == 2, "every month and service total the same")
        }
        checks.check(42, rename(store, "shop", from: "Supabase EU 🐘", to: "Supabase") == nil
                     && read(cardURL) == cardText("Supabase") && read(logURL) == logText, "renaming back gives both files as they were")
        checks.check(42, rename(store, "shop", from: "Supabase", to: "supabase") == nil && read(cardURL) == cardText("supabase"), "a change of capitals only")
        _ = rename(store, "shop", from: "supabase", to: "Supabase")
        checks.check(42, rename(store, "shop", from: "Bare", to: "Old name") == nil
                     && store.bills["shop"]?.map(\.key) == ["Supabase", "Supabase", "Sentry", "Old name"],
                     "a service with no bills takes over bills left under its new name")
        try? FileManager.default.removeItem(at: logURL)
        checks.check(42, rename(store, "shop", from: "Old name", to: "Bare") == nil
                     && !FileManager.default.fileExists(atPath: logURL.path()), "a card with no log: renamed, no log made")
    }

    private static func checkRenameShared(_ store: CardStore, _ checks: Checks) {
        let error = rename(store, "shared", from: "apple", to: "Apple Developer")
        checks.check(43, error == nil && read(sharedURL) == sharedText.replacingOccurrences(of: "` apple ·", with: "` Apple Developer ·"),
                     "shared: only the name changed, the id stays")
        checks.check(43, read(sharedLogURL) == "2026-03\tapple\t99\n", "shared.log not touched")
        guard let shop = store.card("shop") else { return }
        let row = CostHistory.app(shop, shared: store.shared, all: store.cards, bills: store.bills, through: month("2026-12")).services.last
        checks.check(43, row?.name == "Apple Developer" && row?.sharedID == "apple" && row?.total == 99, "the app's part follows the id to the new name")
    }

    /// Locked files refuse the replace that an atomic write ends with.
    private static func checkRenameFailedWrites(_ checks: Checks) {
        for (locked, label) in [(cardURL, "card can't be written: the log is put back"), (logURL, "log can't be written: the card isn't touched")] {
            guard let store = renameStore() else { return }
            let files = FileManager.default
            try? files.setAttributes([.immutable: true], ofItemAtPath: locked.path())
            let error = rename(store, "shop", from: "Supabase", to: "Supabase EU")
            try? files.setAttributes([.immutable: false], ofItemAtPath: locked.path())
            checks.check(44, error != nil && !(error is ServiceRename.Problem), "\(locked.lastPathComponent) locked: \(error?.localizedDescription ?? "no error")")
            checks.check(44, read(cardURL) == cardText("Supabase") && read(logURL) == logText, label)
            checks.check(44, store.card("shop")?.services.first?.name == "Supabase"
                         && store.bills["shop"]?.first?.key == "Supabase", "the store still shows the old name")
        }
        checkRenameOddLogs(checks)
        // As left by a stop between the two writes: bills renamed, service not.
        guard let store = renameStore() else { return }
        let half = logText.replacingOccurrences(of: "\tSupabase\t", with: "\tSupabase EU\t")
        try? half.write(to: logURL, atomically: true, encoding: .utf8)
        checks.check(44, rename(store, "shop", from: "Supabase", to: "Supabase EU") == nil
                     && read(cardURL) == cardText("Supabase EU") && read(logURL) == half, "a half-done rename is finished by renaming again")
    }

    private static func checkRenameOddLogs(_ checks: Checks) {
        guard let closed = renameStore() else { return }
        let files = FileManager.default
        try? files.setAttributes([.posixPermissions: 0o000], ofItemAtPath: costsURL.path())
        let error = rename(closed, "shop", from: "Supabase", to: "Supabase EU")
        try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: costsURL.path())
        checks.check(44, error != nil && read(cardURL) == cardText("Supabase") && read(logURL) == logText,
                     "costs folder can't be opened: refused, not taken as a card with no log")

        guard let store = renameStore() else { return }
        let odd = "2026-07\tSupabase\t1\r2026-08\tSupabase\t2\u{2028}2026-09\tSupabase\t3\n"
        try? odd.write(to: logURL, atomically: true, encoding: .utf8)
        checks.check(44, rename(store, "shop", from: "Supabase", to: "Supabase EU") == nil
                     && read(logURL) == odd.replacingOccurrences(of: "Supabase", with: "Supabase EU"),
                     "bills split by unusual line breaks are all renamed, the breaks kept")
    }

    // MARK: Pins

    private static func checkPinSwap(_ checks: Checks) {
        let head = "## Links\n"
        func link(_ number: Int, _ pinned: Bool) -> String { "- [L\(number)](https://example.com/\(number))\(pinned ? " #pin" : "")\n" }
        func url(_ number: Int) -> URL { URL(string: "https://example.com/\(number)")! }
        let text = head + (1...8).map { link($0, $0 <= 7) }.joined()
        let swapped = CardWriter.apply(.replacePins(drop: [url(6), url(7)], pin: url(8)), to: text)
        checks.check(45, swapped == head + (1...8).map { link($0, $0 <= 5 || $0 == 8) }.joined(), "one write pins the new link and unpins the ones it replaces")
        checks.check(45, CardWriter.apply(.replacePins(drop: [url(6)], pin: url(9)), to: text) == text
                     && CardWriter.apply(.replacePins(drop: [url(6)], pin: url(1)), to: text) == text,
                     "a link that is gone or pinned already: nobody loses a pin")
        let again = ["https://example.com/3", "HTTPS://Example.com/8"].compactMap(URL.init(string:))
        checks.check(45, again.count == 2 && again.allSatisfy { address in
            CardWriter.apply(.addLink(CardLink(title: "Again", url: address, pinned: true), drop: [url(6), url(7)]), to: text) == text
        }, "an address already in the links is not added again and nobody loses a pin")
        let bare = head + "- [Site](https://example.com)\n"
        checks.check(45, URL(string: "https://example.com/").map { slash in
            CardWriter.apply(.addLink(CardLink(title: "Site", url: slash, pinned: false)), to: bare) == bare
        } ?? false, "a bare host with the slash a browser adds is the same address")
        checks.check(45, CardWriter.apply(.addLink(CardLink(title: "L9", url: url(9), pinned: true), drop: [url(6), url(7)]), to: text)
                     == head + (1...8).map { link($0, $0 <= 5) }.joined() + link(9, true), "a new pinned link and the unpins in one write")
        let twice = head + link(1, false) + link(1, true)
        checks.check(45, CardWriter.apply(.setPinned(url: url(1), false), to: twice) == head + link(1, false) + link(1, false),
                     "one address on two lines: the pinned one is unpinned")
    }

    // MARK: Old note line

    private static func checkNoteLine(_ checks: Checks) {
        let text = "---\nname: Old\nnote:   projects/old.md  # kept\nstate: Fine\n---\n\n## Links\n- [A](https://a.example) #pin\n"
        let card = CardParser.parse(text, id: "old")
        checks.check(46, card.skipped.isEmpty && card.state == "Fine", "a note: line is not reported")
        let edited = CardWriter.apply(.setShared(id: "x", uses: true), to: text)
        checks.check(46, CardWriter.rewrite(text) == text && edited == text.replacingOccurrences(of: "Fine\n", with: "Fine\nshared: [x]\n"),
                     "the note: line stays byte for byte through an edit")
    }
}

@MainActor
private final class RenameBox {
    var error: Error?
    var done = false
}
#endif
