import Foundation
import OrbitCore

/// One-line summaries over "Since you looked", by the exact set of lines they were made from, kept
/// on this Mac. A new line means a new summary; the old one is never shown over different lines.
@MainActor @Observable
final class SinceSummaries {
    static let shared = SinceSummaries()

    private static let key = "orbit.sinceSummary.2"
    private static let keep = 40

    private var saved: [String: String]
    private var asked: Set<String> = []

    private init() {
        saved = UserDefaults.standard.dictionary(forKey: Self.key) as? [String: String] ?? [:]
    }

    /// The summary for these lines, or nil until the model answers (and for good on a Mac without it).
    func summary(app: String, lines: [LogLine]) -> String? {
        guard lines.count >= 2 else { return nil }
        let key = Self.key(app, lines)
        if let text = saved[key] { return text }
        if !asked.contains(key), OnDeviceAI.isAvailable {
            Task { await prepare(app: app, lines: lines) }
        }
        return nil
    }

    /// Asks the model once for these lines and keeps the answer.
    func prepare(app: String, lines: [LogLine]) async {
        let key = Self.key(app, lines)
        guard lines.count >= 2, saved[key] == nil, !asked.contains(key) else { return }
        asked.insert(key)
        guard let text = await OnDeviceAI.shared.summarize(app: app, lines: lines.map(\.text)) else { return }
        if saved.count >= Self.keep { saved.removeAll() }
        saved[key] = text
        UserDefaults.standard.set(saved, forKey: Self.key)
    }

    private static func key(_ app: String, _ lines: [LogLine]) -> String {
        app + "\n" + lines.map(\.text).joined(separator: "\n")
    }
}
