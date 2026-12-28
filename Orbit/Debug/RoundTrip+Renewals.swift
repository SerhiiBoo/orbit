#if DEBUG
import OrbitCore

/// Checks for which yearly services show as about to renew. Prints `OK …` or `FAIL …`.
@MainActor
extension RoundTrip {
    static func checkRenewals() -> Bool {
        print("== Renewals")
        let checks = Checks()
        let cases: [(label: String, line: String, now: String, expected: String?)] = [
            ("this month", "from 2025-11 · $99/yr", "2026-11", "2026-11 99"),
            ("next month", "from 2025-11 · $99/yr", "2026-10", "2026-11 99"),
            ("two months away", "from 2025-11 · $99/yr", "2026-09", nil),
            ("the month after", "from 2025-11 · $99/yr", "2026-12", nil),
            ("December to January", "from 2025-01 · $99/yr", "2026-12", "2027-01 99"),
            ("many years on", "from 2020-03 · $99/yr", "2027-02", "2027-03 99"),
            ("the month it was bought", "from 2026-12 · $8/yr", "2026-12", nil),
            ("a start next month", "from 2027-01 · $8/yr", "2026-12", nil),
            ("price changed mid-year keeps the month", "from 2025-03 · $99/yr to 2025-09 · $120/yr", "2026-03", "2026-03 120"),
            ("price changed mid-year adds no second month", "from 2025-03 · $99/yr to 2025-09 · $120/yr", "2026-09", nil),
            ("stopped before", "from 2025-01 · stopped 2026-06 · $99/yr", "2026-12", nil),
            ("stops in the renewal month", "from 2025-01 · stopped 2027-01 · $99/yr", "2026-12", nil),
            ("no start", "$99/yr", "2026-12", nil),
            ("monthly", "from 2025-01 · $25/mo", "2026-12", nil),
            ("free", "from 2025-01 · $0/yr", "2026-12", nil),
        ]
        for (index, item) in cases.enumerated() {
            let card = CardParser.parse("# X\n\n## Services\n- Svc · x · \(item.line)\n", id: "x")
            guard card.services.count == 1, let now = Month(text: item.now) else {
                checks.check(index + 1, false, "\(item.label): could not read the case")
                continue
            }
            let shown = Renewal.upcoming(card.services, now: now).first.map { "\($0.month.text) \($0.amount)" }
            checks.check(index + 1, shown == item.expected, "\(item.label) (\(item.now)): \(shown ?? "hidden")")
        }
        return checks.ok
    }
}
#endif
