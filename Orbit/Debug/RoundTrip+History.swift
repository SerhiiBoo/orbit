#if DEBUG
import Foundation
import OrbitCore

/// Checks for cost history: dated service lines. Prints `OK …` or `FAIL …`.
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
        Month(text: text) ?? Month.current()
    }
}
#endif
