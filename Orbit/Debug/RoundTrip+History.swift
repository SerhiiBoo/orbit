#if DEBUG
import Foundation
import OrbitCore

/// Checks for cost history: dated service lines and bill logs. Prints `OK …` or `FAIL …`.
@MainActor
extension RoundTrip {
    private static let servicesCard = "# X\n\n## Services\n"

    static func checkServiceLines() -> Bool {
        print("== Dated service lines")
        let checks = Checks()
        let supabase = "- Supabase · accounts, edge functions · from 2025-10 · $0 to 2026-05 · $25/mo"
        let expo = "- Expo EAS · builds before native · from 2025-10 · stopped 2026-01 · $19/mo"
        let apple = "- `apple-developer` Apple Developer Program · team · from 2025-03 · $99/yr"
        checkServiceLine(supabase, checks) {
            $0.start == month("2025-10") && $0.earlier == [PricePeriod(price: .free, until: month("2026-05"))]
                && $0.price == .monthly(25) && $0.stopped == nil && $0.purpose == "accounts, edge functions"
        }
        checkServiceLine(expo, checks) {
            $0.start == month("2025-10") && $0.stopped == month("2026-01") && $0.earlier.isEmpty
                && $0.price == .monthly(19) && $0.purpose == "builds before native"
        }
        checkServiceLine(apple, checks) {
            $0.sharedID == "apple-developer" && $0.name == "Apple Developer Program" && $0.start == month("2025-03")
                && $0.price == .yearly(99) && $0.purpose == "team"
        }
        let oldLines: [(String, String, Price)] = [
            ("- Domain vivipets.app · site and email · $8/yr", "site and email", .yearly(8)),
            ("- Resend · emails from the site · ?", "emails from the site", .unknown),
            ("- Resend · sign-in emails", "sign-in emails", .unknown),
        ]
        for (line, purpose, price) in oldLines {
            checkServiceLine(line, checks) {
                $0.start == nil && $0.earlier.isEmpty && $0.stopped == nil && $0.purpose == purpose && $0.price == price
            }
        }
        checkPriceIn(supabase, expo, checks)
        checkMonth(checks)
        return checks.ok
    }

    private static func checkServiceLine(_ line: String, _ checks: Checks, _ fields: (ServiceLine) -> Bool) {
        guard let parsed = CardParser.parse(servicesCard + line + "\n", id: "x").services.first else {
            checks.check(1, false, "parse \(line)")
            return
        }
        let written = CardWriter.apply(.addService(parsed), to: servicesCard)
        let same = written == servicesCard + line + "\n"
        checks.check(1, same && fields(parsed), "parse and write \(line)\(same ? "" : "  → wrote \(written.split(separator: "\n").last ?? "")")")
    }

    private static func checkPriceIn(_ supabaseLine: String, _ expoLine: String, _ checks: Checks) {
        let card = CardParser.parse(servicesCard + supabaseLine + "\n" + expoLine + "\n", id: "x")
        guard card.services.count == 2 else {
            checks.check(2, false, "price(in:) lines parsed")
            return
        }
        let supabase = card.services[0], expo = card.services[1]
        checks.check(2, supabase.price(in: month("2025-09")) == nil, "price(in:) Supabase 2025-09 is nil (before start)")
        checks.check(2, supabase.price(in: month("2026-04")) == .free, "price(in:) Supabase 2026-04 is $0")
        checks.check(2, supabase.price(in: month("2026-05")) == .monthly(25), "price(in:) Supabase 2026-05 is $25/mo")
        checks.check(2, expo.price(in: month("2026-01")) == nil, "price(in:) Expo 2026-01 is nil (stopped)")
        checks.check(2, expo.price(in: month("2025-12")) == .monthly(19), "price(in:) Expo 2025-12 is $19/mo")
    }

    private static func checkMonth(_ checks: Checks) {
        let march = month("2026-03")
        checks.check(3, march.text == "2026-03" && march.adding(-3).text == "2025-12" && march.adding(10).text == "2027-01",
                     "Month text and adding across years")
        checks.check(3, month("2025-11").months(to: month("2026-02")).map(\.text) == ["2025-11", "2025-12", "2026-01", "2026-02"]
                     && march.months(to: month("2026-01")).isEmpty,
                     "Month months(to:) is inclusive, empty when the end is earlier")
        checks.check(3, Month(text: "2026-13") == nil && Month(text: "2026-3") == nil && Month(text: " 2026-03") == nil,
                     "Month(text:) reads only YYYY-MM")
    }

    static func month(_ text: String) -> Month {
        guard let month = Month(text: text) else { fatalError("bad month in a roundtrip check: \(text)") }
        return month
    }

    // MARK: Bill logs

    private static let handLog = "2026-06\tResend\t4.00\n2026-06\tX\t12abc\n2026-13\tY\t1\ngarbage"

    static func checkBills(seed: URL) -> Bool {
        print("== Bill logs on a copy of the seed cards in \(storeFolder.path())")
        let checks = Checks()
        let log = storeFolder.appending(path: "costs/vivi.log")
        guard setUpBillStore(seed: seed, log: log), let defaults = UserDefaults(suiteName: defaultsSuite) else {
            print("FAIL could not set up the bill store copy")
            return false
        }
        defaults.removePersistentDomain(forName: defaultsSuite)
        let store = CardStore(folder: storeFolder, defaults: defaults)
        waitLoaded(store)
        checks.check(1, store.bills["vivi"] == [bill("2026-06", "Resend", "4")],
                     "hand-written log read; bad amount, bad month and garbage lines skipped")

        do {
            try store.logBill("vivi", bill("2026-07", "Supabase", "31.40"))
            try store.logBill("vivi", bill("2026-07", "Supabase", "2.00"))
        } catch {
            checks.check(2, false, "logBill: \(error.localizedDescription)")
        }
        let supabase = store.bills["vivi"]?.filter { $0.key == "Supabase" && $0.month == month("2026-07") } ?? []
        checks.check(2, supabase.map(\.amount) == [Decimal(string: "31.40"), Decimal(string: "2")],
                     "two bills for Supabase 2026-07 in the store right after logBill")
        let appended = handLog + "\n2026-07\tSupabase\t31.40\n2026-07\tSupabase\t2\n"
        checks.check(2, read(log) == appended, "logBill appends one line each, after a last line with no newline")

        let fresh = CardStore(folder: storeFolder, defaults: defaults)
        waitLoaded(fresh)
        checks.check(2, fresh.bills["vivi"]?.count == 3 && fresh.bills["vivi"] == store.bills["vivi"],
                     "a new store reads the same 3 bills from disk")

        let error = rename(store, "vivi", from: "Supabase", to: "Supabase EU")
        checks.check(3, error == nil, "renameService: \(error?.localizedDescription ?? "done")")
        let renamed = handLog + "\n2026-07\tSupabase EU\t31.40\n2026-07\tSupabase EU\t2\n"
        checks.check(3, read(log) == renamed, "renameService changes only the Supabase lines; other lines byte-identical")
        checks.check(3, store.bills["vivi"]?.map(\.key) == ["Resend", "Supabase EU", "Supabase EU"], "renamed keys in the store")

        checkSharedAndBadKey(store, defaults, checks)
        checkCRLFAndDollar(defaults, checks)
        return checks.ok
    }

    private static func checkCRLFAndDollar(_ defaults: UserDefaults, _ checks: Checks) {
        let log = storeFolder.appending(path: "costs/mandry.log")
        let text = "2026-05\tOpen-Meteo\t$31.40\r\n2026-05\tSentry\t2\r\n"
        do {
            try text.write(to: log, atomically: true, encoding: .utf8)
        } catch {
            checks.check(5, false, "write CRLF log: \(error.localizedDescription)")
            return
        }
        let store = CardStore(folder: storeFolder, defaults: defaults)
        waitLoaded(store)
        checks.check(5, store.bills["mandry"] == [bill("2026-05", "Open-Meteo", "31.40"), bill("2026-05", "Sentry", "2")],
                     "CRLF lines and a $ amount read")
        do {
            if let error = rename(store, "mandry", from: "Open-Meteo", to: "Open-Meteo EU") { throw error }
            try store.logBill("mandry", bill("2026-06", "Sentry", "3"))
        } catch {
            checks.check(5, false, "CRLF rename and log: \(error.localizedDescription)")
        }
        checks.check(5, read(log) == "2026-05\tOpen-Meteo EU\t$31.40\r\n2026-05\tSentry\t2\r\n2026-06\tSentry\t3\r\n",
                     "CRLF rename keeps line endings and $; append adds no blank line")
    }

    // MARK: Month costs

    static func checkHistory() -> Bool {
        print("== Month costs")
        let checks = Checks()
        let through = month("2026-04")
        var a = historyCard(id: "a", [
            "- Supa · x · from 2026-01 · $0 to 2026-03 · $25/mo",
            "- Dom · y · from 2026-02 · $12/yr",
            "- Old · z · from 2025-11 · stopped 2026-01 · $10/mo",
        ])
        a.shared = ["ad"]
        var b = historyCard(id: "b", ["- K · k · from 2026-02 · $5/mo"])
        b.shared = ["ad"]
        let c = historyCard(id: "c", ["- Q · q · ?"])
        let shared = historyCard(id: "shared", ["- `ad` Apple · t · from 2026-03 · $99/yr"])
        let all = [a, b, c]
        let bills: [String: [Bill]] = [
            "a": [bill("2026-04", "Supa", "31.40"), bill("2026-02", "Ghost", "3")],
            "c": [bill("2026-01", "Q", "7")],
        ]
        let historyA = CostHistory.app(a, shared: shared, all: all, bills: bills, through: through)
        checkMonths(historyA, ["2025-11": "10", "2025-12": "10", "2026-01": "0", "2026-02": "15", "2026-03": "74.50", "2026-04": "31.40"],
                    total: "140.90", "A", checks)
        checks.check(1, historyA.services.contains { $0.name == "Ghost" && $0.billsOnly && $0.total == 3 }
                     && historyA.services.filter(\.billsOnly).count == 1,
                     "A has one bills-only row: Ghost")
        let historyB = CostHistory.app(b, shared: shared, all: all, bills: bills, through: through)
        checkMonths(historyB, ["2026-02": "5", "2026-03": "54.50", "2026-04": "5"], total: "64.50", "B (starts 2026-02)", checks)
        let historyC = CostHistory.app(c, shared: shared, all: all, bills: bills, through: through)
        checkMonths(historyC, ["2026-01": "7"], total: "7", "C (unknown price, no from, one bill)", checks)
        let sharedHistory = CostHistory.shared(shared, all: all, bills: bills, through: through)
        checkMonths(sharedHistory, ["2026-03": "99"], total: "99", "shared", checks)
        let histories = CostHistory.all(cards: all, shared: shared, bills: bills, through: through)
        checks.check(2, histories.map(\.cardID) == ["a", "b", "c"]
                     && historyA.sum(month("2026-02")...month("2026-03")) == decimal("89.50"),
                     "all() lists every app that spent; sum(2026-02...2026-03) for A is 89.50")
        checkStoppedApps(through: through, checks)
        checkWorkSplit(through: through, checks)
        return checks.ok
    }

    /// G has 3 commits and H 1 in March; nobody committed in February or April, so those split equally.
    private static func checkWorkSplit(through: Month, _ checks: Checks) {
        var g = historyCard(id: "g", ["- K · k · from 2026-02 · $1/mo"])
        g.shared = ["cl"]
        var h = historyCard(id: "h", ["- K · k · from 2026-02 · $1/mo"])
        h.shared = ["cl"]
        let shared = historyCard(id: "shared", ["- `cl` Claude · sub · split by work · from 2026-02 · $100/mo"])
        let commits: WorkCommits = ["g": [month("2026-03"): 3], "h": [month("2026-03"): 1, month("2025-01"): 9]]
        let all = [g, h]
        checks.check(3, shared.services.first?.splitByWork == true && shared.services.first?.start == month("2026-02")
                     && shared.services.first?.purpose == "sub", "`split by work` reads as a marker, not purpose")
        let historyG = CostHistory.app(g, shared: shared, all: all, bills: [:], through: through, commits: commits)
        checkMonths(historyG, ["2026-02": "51", "2026-03": "76", "2026-04": "51"], total: "178", "G (75% of March by work)", checks)
        let historyH = CostHistory.app(h, shared: shared, all: all, bills: [:], through: through, commits: commits)
        checkMonths(historyH, ["2026-02": "51", "2026-03": "26", "2026-04": "51"], total: "128", "H (25% of March by work)", checks)
        let sharedHistory = CostHistory.shared(shared, all: all, bills: [:], through: through)
        checks.check(3, historyG.total + historyH.total - 6 == sharedHistory.total, "split parts add up to the shared total once")
        let costG = Costs.app(g, shared: shared, all: all, commits: commits)
        checks.check(3, costG.shares.first?.note == "split by work · 75% here" || Month.current() > through.adding(11),
                     "popover note: \(costG.shares.first?.note ?? "none")")
        let equal = Costs.app(g, shared: shared, all: all)
        checks.check(3, equal.shares.first?.perMonth == 50, "no commits read yet: equal split")
    }

    private static func checkStoppedApps(through: Month, _ checks: Checks) {
        let d = historyCard(id: "d", ["- Old · z · from 2025-11 · stopped 2026-01 · $10/mo"])
        let outside = CostHistory.app(d, shared: nil, all: [d], bills: ["d": [bill("2026-02", "Old", "4")]], through: through)
        checkMonths(outside, ["2025-11": "10", "2025-12": "10", "2026-02": "4"], total: "24", "D (bill for Old after its stop month)", checks)

        var e = historyCard(id: "e", ["- Old · z · from 2025-11 · stopped 2026-02 · $10/mo"])
        e.shared = ["host"]
        var f = historyCard(id: "f", ["- K · k · from 2026-01 · $5/mo"])
        f.shared = ["host"]
        let shared = historyCard(id: "shared", ["- `host` Hosting · h · from 2026-01 · $10/mo"])
        let historyE = CostHistory.app(e, shared: shared, all: [e, f], bills: [:], through: through)
        checkMonths(historyE, ["2025-11": "10", "2025-12": "10", "2026-01": "15"], total: "35", "E (all own services stopped 2026-02: no share from then)", checks)
        let historyF = CostHistory.app(f, shared: shared, all: [e, f], bills: [:], through: through)
        checkMonths(historyF, ["2026-01": "10", "2026-02": "15", "2026-03": "15", "2026-04": "15"], total: "55", "F (whole share once E stopped)", checks)
    }

    // MARK: Edits

    static func checkHistoryEdits(seed: URL) -> Bool {
        print("== Price history edits on \(storeFolder.path())")
        let checks = Checks()
        let lines = [
            "- Supabase · x · from 2025-10 · $0",
            "- A · a · from 2025-10 · $10/mo",
            "- Dom · y · $8/yr",
            "- Expo · b · from 2025-10 · $19/mo",
            "- Claude · sub · split by work · from 2025-10 · $100/mo",
        ]
        let head = "---\nname: Edits\nstatus: active\n---\n\n# Edits\n\n## Roadmap\n\n- [ ] Keep me\n\n## Services\n\n"
        let tail = "\n## Ideas\n\n- stays as is\n"
        let url = storeFolder.appending(path: "edits.md")
        guard let defaults = UserDefaults(suiteName: defaultsSuite) else { return false }
        do {
            try (head + lines.joined(separator: "\n") + "\n" + tail).write(to: url, atomically: true, encoding: .utf8)
        } catch {
            print("FAIL write edits.md: \(error.localizedDescription)")
            return false
        }
        let store = CardStore(folder: storeFolder, defaults: defaults)
        waitLoaded(store)
        let steps: [(CardEdit, Int, String)] = [
            (.changePrice(service: "Supabase", .monthly(25), from: month("2026-05")), 0, "- Supabase · x · from 2025-10 · $0 to 2026-05 · $25/mo"),
            (.changePrice(service: "Supabase", .monthly(30), from: month("2026-05")), 0, "- Supabase · x · from 2025-10 · $0 to 2026-05 · $30/mo"),
            (.changePrice(service: "A", .monthly(20), from: month("2025-10")), 1, "- A · a · from 2025-10 · $20/mo"),
            (.setStart(service: "Dom", month("2026-02")), 2, "- Dom · y · from 2026-02 · $8/yr"),
            (.stopService(service: "Expo", month("2026-01")), 3, "- Expo · b · from 2025-10 · stopped 2026-01 · $19/mo"),
            (.changePrice(service: "Claude", .monthly(125), from: month("2026-05")), 4,
             "- Claude · sub · split by work · from 2025-10 · $100/mo to 2026-05 · $125/mo"),
        ]
        var expected = lines
        for (number, (edit, index, line)) in steps.enumerated() {
            do {
                try store.edit("edits", edit)
            } catch {
                checks.check(number + 1, false, "\(edit): \(error.localizedDescription)")
                continue
            }
            expected[index] = line
            let written = read(url).components(separatedBy: "\n").first { $0.hasPrefix(String(line.prefix(while: { $0 != "·" }))) } ?? "none"
            checks.check(number + 1, written == line, "\(written)")
        }
        checks.check(7, read(url) == head + expected.joined(separator: "\n") + "\n" + tail, "every other line in edits.md byte-identical")
        return checks.ok
    }

    private static func historyCard(id: String, _ lines: [String]) -> Card {
        CardParser.parse(servicesCard + lines.joined(separator: "\n") + "\n", id: id)
    }

    /// Listed months must match exactly; every other month must be $0.
    private static func checkMonths(_ history: AppHistory, _ expected: [String: String], total: String, _ label: String, _ checks: Checks) {
        let wanted = Dictionary(uniqueKeysWithValues: expected.map { (month($0.key), decimal($0.value)) })
        let monthsMatch = wanted.allSatisfy { history.months[$0.key, default: 0] == $0.value }
            && history.months.allSatisfy { wanted[$0.key] != nil || $0.value == 0 }
        let shown = history.months.sorted { $0.key < $1.key }.map { "\($0.key.text) \($0.value)" }.joined(separator: ", ")
        checks.check(1, monthsMatch && history.total == decimal(total),
                     "\(label) months and total \(total)\(monthsMatch && history.total == decimal(total) ? "" : "  → \(shown); total \(history.total)")")
    }

    private static func decimal(_ text: String) -> Decimal {
        guard let value = Decimal(string: text) else { fatalError("bad amount in a roundtrip check: \(text)") }
        return value
    }

    private static func checkSharedAndBadKey(_ store: CardStore, _ defaults: UserDefaults, _ checks: Checks) {
        let sharedLog = storeFolder.appending(path: "costs/shared.log")
        do {
            try store.logBill("shared", bill("2026-03", "apple-developer", "99"))
        } catch {
            checks.check(4, false, "logBill shared: \(error.localizedDescription)")
        }
        let fresh = CardStore(folder: storeFolder, defaults: defaults)
        waitLoaded(fresh)
        checks.check(4, read(sharedLog) == "2026-03\tapple-developer\t99\n"
                     && fresh.bills["shared"] == [bill("2026-03", "apple-developer", "99")],
                     "shared bill goes to costs/shared.log, created on the first bill, and loads under \"shared\"")

        let before = read(sharedLog)
        var refused = false
        do {
            try store.logBill("shared", bill("2026-03", "a\tb", "1"))
        } catch CardStoreError.invalidBillKey {
            refused = true
        } catch {
            refused = false
        }
        checks.check(4, refused && read(sharedLog) == before, "a key with a tab throws invalidBillKey; nothing written")
    }

    private static func setUpBillStore(seed: URL, log: URL) -> Bool {
        let files = FileManager.default
        do {
            if files.fileExists(atPath: storeFolder.path()) { try files.removeItem(at: storeFolder) }
            try files.copyItem(at: seed, to: storeFolder)
            // The shared check needs to see `shared.log` created by the first bill.
            let sharedLog = storeFolder.appending(path: "costs/shared.log")
            if files.fileExists(atPath: sharedLog.path()) { try files.removeItem(at: sharedLog) }
            try files.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
            try handLog.write(to: log, atomically: true, encoding: .utf8)
            return true
        } catch {
            print("FAIL bill store copy: \(error.localizedDescription)")
            return false
        }
    }

    private static func bill(_ month: String, _ key: String, _ amount: String) -> Bill {
        guard let value = Decimal(string: amount) else { fatalError("bad amount in a roundtrip check: \(amount)") }
        return Bill(month: self.month(month), key: key, amount: value)
    }
}
#endif
