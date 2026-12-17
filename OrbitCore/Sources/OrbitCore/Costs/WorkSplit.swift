import Foundation

/// Commits per month, by card id.
public typealias WorkCommits = [String: [Month: Int]]

/// Splits a shared service by where the work went: each app's part is its share of the commits.
public enum WorkSplit {
    /// `id`'s part (0...1) of the commits of `ids` in `months`; nil when none of them has a commit.
    public static func part(_ id: String, of ids: [String], commits: WorkCommits, months: [Month]) -> Decimal? {
        let counts = ids.map { other in months.reduce(0) { $0 + (commits[other]?[$1] ?? 0) } }
        let total = counts.reduce(0, +)
        guard total > 0, let index = ids.firstIndex(of: id) else { return nil }
        return Decimal(counts[index]) / Decimal(total)
    }

    /// The part over the last 12 months through `now`, used for the "per month now" figure.
    public static func lastYearPart(_ id: String, of ids: [String], commits: WorkCommits, now: Month = .current()) -> Decimal? {
        part(id, of: ids, commits: commits, months: now.adding(-11).months(to: now))
    }

    /// "30%", "<1%" for a part that rounds to nothing.
    public static func percent(_ part: Decimal) -> String {
        let value = NSDecimalNumber(decimal: part * 100).doubleValue
        if value > 0, value < 0.5 { return "<1%" }
        return "\(Int(value.rounded()))%"
    }
}
