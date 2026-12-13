import Foundation

/// Log lines start with release noise the model latches onto: "1.1.1 (249) on main 06827748: calmer
/// Today header". The model gets only what changed.
enum LogText {
    /// The text after a leading version, build, branch, commit hash or "installed"/"shipped"
    /// and their colon; the line as it is when nothing is left after them.
    static func content(_ line: String) -> String {
        let noise = #/^\s*(v?\d+(\.\d+)+\s*)?(\(\d+\)\s*)?(on\s+(main|develop|master|phones?|testflight)\s*)?([0-9a-f]{7,40}\s*)?(installed|shipped|released|uploaded)?\s*:\s*/#
            .ignoresCase()
        guard let match = line.firstMatch(of: noise), match.range.upperBound < line.endIndex else { return line }
        let rest = String(line[match.range.upperBound...]).trimmingCharacters(in: .whitespaces)
        return rest.isEmpty ? line : rest
    }

    /// The version a line starts with, like "1.1.1"; the newest line comes first in the log.
    static func version(_ line: String) -> String? {
        guard let match = line.firstMatch(of: #/^\s*v?(\d+(\.\d+)+)/#) else { return nil }
        return String(match.1)
    }

    /// False when the answer holds a version number that the input never had.
    static func versionsAreFrom(_ input: String, in answer: String) -> Bool {
        answer.matches(of: #/\d+(\.\d+)+/#).allSatisfy { input.contains(String($0.output.0)) }
    }

    /// True when the text says something besides version numbers and the app's name.
    static func saysSomething(_ text: String, app: String) -> Bool {
        let skip: Set<String> = [app.lowercased(), "update", "updates", "updated", "version", "build", "release", "and", "with", "on", "main"]
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
        return words.filter { $0.count >= 3 && !skip.contains($0) }.count >= 2
    }
}
