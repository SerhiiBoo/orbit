import Foundation

/// One real charge: what a service cost in one month.
public struct Bill: Sendable, Equatable {
    public var month: Month
    /// The service name, or the shared id in `shared.log`.
    public var key: String
    public var amount: Decimal

    public init(month: Month, key: String, amount: Decimal) {
        self.month = month
        self.key = key
        self.amount = amount
    }
}

/// `costs/<id>.log`, tab-separated lines written by Orbit or by hand: `2026-07  Supabase  31.40`.
/// Shared services log to `costs/shared.log` by their shared id.
public enum BillLog {
    public static func url(folder: URL, cardID: String) -> URL {
        folder.appending(path: OrbitFiles.costsFolder).appending(path: cardID + ".log")
    }

    /// Bills in file order; lines that don't read as a bill are skipped.
    public static func read(folder: URL, cardID: String) -> [Bill] {
        guard let text = try? CoordinatedFile.read(url(folder: folder, cardID: cardID)) else { return [] }
        return parse(text)
    }

    static func parse(_ text: String) -> [Bill] {
        text.components(separatedBy: .newlines).compactMap(bill)
    }

    static func bill(_ line: String) -> Bill? {
        // A CRLF file split on "\n" leaves "\r" on each line.
        let fields = line.components(separatedBy: "\t").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard fields.count >= 3, let month = Month(text: fields[0]), !fields[1].isEmpty,
              let amount = amount(fields[2]) else { return nil }
        return Bill(month: month, key: fields[1], amount: amount)
    }

    /// Plain dollars: `31.40`, `$31.40`, `99`, `-5` for a refund. Nothing else on the field.
    static func amount(_ field: String) -> Decimal? {
        let text = field.hasPrefix("$") ? String(field.dropFirst()) : field
        let digits = text.hasPrefix("-") ? text.dropFirst() : Substring(text)
        let parts = digits.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), !parts[0].isEmpty,
              parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              parts.count == 1 || !parts[1].isEmpty else { return nil }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func line(_ bill: Bill) -> String {
        "\(bill.month.text)\t\(bill.key)\t\(text(bill.amount))"
    }

    /// Whole dollars without cents (`99`), anything else with two or more decimals (`31.40`).
    static func text(_ amount: Decimal) -> String {
        let plain = NSDecimalNumber(decimal: amount).description(withLocale: Locale(identifier: "en_US_POSIX"))
        guard let dot = plain.firstIndex(of: ".") else { return plain }
        return plain.distance(from: dot, to: plain.endIndex) == 2 ? plain + "0" : plain
    }

    /// A key must fit in one tab-separated field.
    static func isValidKey(_ key: String) -> Bool {
        !key.isEmpty && key == key.trimmingCharacters(in: .whitespaces) && !key.contains { $0 == "\t" || $0.isNewline }
    }

    /// The text with one bill line added at the end, on a line of its own.
    static func appending(_ bill: Bill, to text: String) -> String {
        let newline = text.contains("\r\n") ? "\r\n" : "\n"
        // Swift reads "\r\n" as one character, so `hasSuffix("\n")` misses it.
        let start = text.isEmpty || text.unicodeScalars.last == "\n" ? text : text + newline
        return start + line(bill) + newline
    }

    /// The text with the key field changed from `old` to `new` on bill lines only; every other byte kept.
    static func renaming(_ text: String, from old: String, to new: String) -> String {
        var result = ""
        var line = ""
        // Splits at the same characters as `parse`, so every bill that is read is renamed.
        for scalar in text.unicodeScalars {
            if CharacterSet.newlines.contains(scalar) {
                result += renamingLine(line, from: old, to: new)
                result.unicodeScalars.append(scalar)
                line = ""
            } else {
                line.unicodeScalars.append(scalar)
            }
        }
        return result + renamingLine(line, from: old, to: new)
    }

    private static func renamingLine(_ line: String, from old: String, to new: String) -> String {
        guard let bill = bill(line), bill.key == old else { return line }
        var fields = line.components(separatedBy: "\t")
        fields[1] = new
        return fields.joined(separator: "\t")
    }
}
