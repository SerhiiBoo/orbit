import Foundation

/// Renames a service on a card together with the bills logged under its name.
/// Shared services log bills by their id, so for them only the line in `shared.md` changes.
public enum ServiceRename {
    public enum Problem: Error, Equatable {
        case empty
        /// The name wouldn't read back from the service line, or doesn't fit a bill line.
        case unusable
        /// Another service on the card has this name.
        case taken
        /// Two services on the card have the old name, so their bills can't be told apart.
        case twice
        /// Bills are logged under both names; renaming would mix them for good.
        case bothBilled
        /// No service on the card has the old name.
        case notFound
        /// The bills were renamed, the card wasn't, and the bills couldn't be put back.
        /// Renaming to the same name again finishes it.
        case unfinished
    }

    /// The name as it is written to both files: one line, no tabs, no spaces around it.
    public static func cleaned(_ name: String) -> String {
        CardSyntax.oneLine(name.replacingOccurrences(of: "\t", with: " "))
    }

    /// Why the service `old` can't be called `new` (a cleaned name), or nil when it can.
    /// `bills` are the card's own bills; empty for shared services.
    public static func problem(_ old: String, to new: String, on card: Card, bills: [Bill]) -> Problem? {
        guard !new.isEmpty else { return .empty }
        let matches = card.services.filter { $0.name == old }
        guard let service = matches.first else { return .notFound }
        guard matches.count == 1 else { return .twice }
        let probe = ServiceLine(sharedID: service.sharedID, name: new, purpose: "x", price: .free)
        guard BillLog.isValidKey(new), CardSyntax.service(CardSyntax.serviceLine(probe)) == probe else { return .unusable }
        let others = card.services.filter { $0.name != old }
        guard !others.contains(where: { $0.name.caseInsensitiveCompare(new) == .orderedSame }) else { return .taken }
        let keys = Set(bills.map(\.key))
        return new != old && keys.contains(old) && keys.contains(new) ? .bothBilled : nil
    }

    struct Written: Sendable {
        let card: CoordinatedFile.Change
        /// The bill log's text; nil when the card has no log.
        let bills: String?
    }

    /// Checks the name against the files as they are now, then writes the log and the card.
    /// The log goes first: if Orbit is stopped between the two writes, the same rename can be done again.
    static func write(_ old: String, to new: String, card: URL, log: URL?) throws -> Written {
        guard let log else {
            let change = try CoordinatedFile.update(card) { try renaming($0, from: old, to: new, bills: []) }
            return Written(card: change, bills: nil)
        }
        do {
            let (bills, change) = try CoordinatedFile.updateBoth(log, card) { log, text in
                let renamed = try renaming(text, from: old, to: new, bills: BillLog.parse(log ?? ""))
                return (log.map { BillLog.renaming($0, from: old, to: new) }, renamed)
            }
            return Written(card: change, bills: bills?.after)
        } catch CoordinatedFile.Failure.firstNotRestored {
            throw Problem.unfinished
        }
    }

    /// The card's text with only the name on the service line changed.
    private static func renaming(_ text: String, from old: String, to new: String, bills: [Bill]) throws -> String {
        if let problem = problem(old, to: new, on: CardParser.parse(text, id: ""), bills: bills) { throw problem }
        var lines = TextLines(text)
        guard let section = lines.section("Services"),
              let index = section.body.first(where: { CardSyntax.service(lines[$0])?.name == old }),
              let service = CardSyntax.service(lines[index]) else { throw Problem.notFound }
        let line = lines[index]
        // A shared id can hold the name's text too, so look after its closing backtick.
        let idEnd = service.sharedID == nil ? nil : line.range(of: "`\(service.sharedID ?? "")`")?.upperBound
        guard let range = line.range(of: old, range: (idEnd ?? line.startIndex)..<line.endIndex) else { throw Problem.notFound }
        var expected = service
        expected.name = new
        lines[index] = line.replacingCharacters(in: range, with: new)
        guard CardSyntax.service(lines[index]) == expected else { throw Problem.unusable }
        return lines.text
    }
}
