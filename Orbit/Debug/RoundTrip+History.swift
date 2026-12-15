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

    private static func month(_ text: String) -> Month {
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

        do {
            try store.renameBills("vivi", from: "Supabase", to: "Supabase EU")
        } catch {
            checks.check(3, false, "renameBills: \(error.localizedDescription)")
        }
        let renamed = handLog + "\n2026-07\tSupabase EU\t31.40\n2026-07\tSupabase EU\t2\n"
        checks.check(3, read(log) == renamed, "renameBills changes only the Supabase lines; other lines byte-identical")
        checks.check(3, store.bills["vivi"]?.map(\.key) == ["Resend", "Supabase EU", "Supabase EU"], "renamed keys in the store")

        checkSharedAndBadKey(store, defaults, checks)
        return checks.ok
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
