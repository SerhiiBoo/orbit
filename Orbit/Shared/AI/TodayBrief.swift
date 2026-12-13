import Foundation
import OrbitCore

/// The Overview's one-line brief: the first step marked @you in each active app, and log lines from
/// the last three days. Kept on this Mac by its exact input, so it changes only when they do.
@MainActor @Observable
final class TodayBrief {
    static let shared = TodayBrief()

    private static let key = "orbit.todayBrief.2"

    private var saved: (input: String, text: String)?
    private var asked: Set<String> = []

    private init() {
        if let stored = UserDefaults.standard.dictionary(forKey: Self.key) as? [String: String],
           let input = stored["input"], let text = stored["text"] {
            saved = (input, text)
        }
    }

    /// The brief for these cards, or nil until the model answers (and for good on a Mac without it).
    func brief(_ cards: [Card]) -> String? {
        let input = Self.input(cards)
        if saved?.input == input.key { return saved?.text }
        if !asked.contains(input.key), OnDeviceAI.isAvailable {
            Task { await prepare(cards) }
        }
        return nil
    }

    func prepare(_ cards: [Card]) async {
        let input = Self.input(cards)
        guard saved?.input != input.key, !asked.contains(input.key) else { return }
        asked.insert(input.key)
        guard let text = await OnDeviceAI.shared.brief(needsYou: input.needsYou, done: input.done) else { return }
        saved = (input.key, text)
        UserDefaults.standard.set(["input": input.key, "text": text], forKey: Self.key)
    }

    static func input(_ cards: [Card]) -> (needsYou: [String], done: [String], key: String) {
        // The cards come in Overview order (pins, then latest work), so the first ones matter most.
        let active = cards.filter { $0.status == .active }
        let needsYou = active.compactMap { card in
            card.openSteps.first { $0.owner == .you }.map { "\(card.name): \($0.title)" }
        }
        .prefix(3)
        let since = Calendar.current.date(byAdding: .day, value: -3, to: .now) ?? .now
        let done = active
            .flatMap { card in card.log.filter { $0.date >= since }.map { (date: $0.date, text: "\(card.name): \(LogText.content($0.text))") } }
            .sorted { $0.date > $1.date }
            .prefix(4)
            .map(\.text)
        let key = (Array(needsYou) + ["|"] + done).joined(separator: "\n")
        return (Array(needsYou), done, key)
    }
}
