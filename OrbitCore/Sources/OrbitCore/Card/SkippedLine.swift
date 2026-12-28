import Foundation

/// A card line Orbit dropped or misread. Text kept on purpose (unknown sections and keys, prose, notes) is never one.
public struct SkippedLine: Sendable, Equatable, Identifiable {
    public enum Reason: Sendable, Equatable {
        /// Not written the way its section needs, so it is missing.
        case shape
        /// A log line that doesn't start with a date.
        case logDate
        /// A date that isn't in the calendar (`2026-02-30`), so another day shows.
        case noSuchDay
        /// A step's note after an empty line.
        case cutOff
        /// A second section with the same heading; only the first is read.
        case secondSection
        /// The text where the price goes. The start month before it can be lost too.
        case price(String, losesStart: Bool)
        case priceNotLast
        /// `from Dec 2026`: a month in a form Orbit doesn't read.
        case month(String)
        /// History parts that don't come right before the price.
        case monthNotLast
        case status(String)
        case updated
        /// Lines under a key that is read from one line only, or past the end of `actions:`.
        case nested
        /// `devices: iPhone, Mac` with no brackets reads as one name.
        case list
        /// An action with no `id` or no `run`.
        case action
    }

    /// Line number in the file, from 1.
    public var number: Int
    /// The section heading or the top field the line belongs to.
    public var place: String
    public var text: String
    public var reason: Reason

    public var id: Int { number }
}

extension CardSyntax {
    static let sections = ["Roadmap", "Log", "Links", "Accounts", "Services"]
    static let fields: Set<String> = [
        "name", "status", "accent", "repo", "note", "updated", "state", "shared", "devices", "actions",
    ]

    /// A top-level line meant as a list item, with any marker: `* x`, `1. x`, `-[ ] x`, `[ ] x`.
    /// Rules (`- - -`), empty bullets and prose are not.
    static func isListItem(_ line: String) -> Bool {
        let pattern = #/(?:(?:[-*+•]|\d+[.)])(?=[\s\[])\s*(?:\[[^\]]?\]\s*)?|\[[ xX]\]\s*)(.*)/#
        guard let match = line.wholeMatch(of: pattern) else { return false }
        return match.1.contains { $0.isLetter || $0.isNumber }
    }

    /// `date(_:)` rolls 30 February over to March; this is false for such a day.
    static func isCalendarDay(_ text: String) -> Bool {
        guard let date = date(text) else { return false }
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return text.split(separator: "-").map { Int($0) } == [parts.year, parts.month, parts.day]
    }

    /// Why a service line was misread, or nil when everything on it was understood or is plain purpose text.
    static func serviceProblem(_ service: ServiceLine) -> SkippedLine.Reason? {
        let parts = service.purpose.components(separatedBy: separator)
        let leftover = parts.filter(isHistoryPart)
        if !service.hasPricePart {
            if parts.contains(where: { $0 != "?" && isPriceText($0) }) { return .priceNotLast }
            if let last = parts.last, !leftover.isEmpty || looksLikePrice(last) {
                return .price(last, losesStart: leftover.contains { $0.hasPrefix("from ") })
            }
        }
        if let month = parts.first(where: looksLikeMonthPart) { return .month(month) }
        return leftover.isEmpty ? nil : .monthNotLast
    }

    /// `$25`, `$25/month`, `€5 per month` or `free`, but not a purpose such as `$5 credit`.
    private static func looksLikePrice(_ text: String) -> Bool {
        text.lowercased() == "free" || text.wholeMatch(of: #/[$€£]\s?\d[\d.,]*\s*(?:(?:/|per\b|a\b).*)?/#) != nil
    }

    /// `from Dec 2026`, `stopped 2026-9`, `from 2026-12-01`.
    private static func looksLikeMonthPart(_ text: String) -> Bool {
        !isHistoryPart(text)
            && text.wholeMatch(of: #/(?:from|stopped) (?:[A-Za-z]+ )?\d{4}(?:-\d{1,2}){0,2}/#) != nil
    }
}
