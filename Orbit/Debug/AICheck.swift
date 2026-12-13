#if DEBUG
import AppKit
import OrbitCore

/// `-seed -aiCheck`: asks Apple's on-device model to sort the Vivi seed card's links and sum up its
/// log, prints both next to the keyword guesses, and quits. Seed data only.
enum AICheck {
    @MainActor
    static func run(_ model: AppModel) {
        print("Apple Intelligence available: \(OnDeviceAI.isAvailable)")
        guard let card = model.card("vivi") else {
            print("AICHECK FAILED: no vivi seed card")
            exit(1)
        }
        Snapshot.pump(timeout: 90) {
            let input = card.links.map { (title: $0.title, address: SafeLink.address($0.url)) }
            let started = Date()
            let answer = await OnDeviceAI.shared.categorize(input)
            print(String(format: "== Link groups (%.1f s)", Date().timeIntervalSince(started)))
            for (index, link) in card.links.enumerated() {
                let guess = LinkCategories.guess(link).title
                let ai = answer[index]?.title ?? "-"
                let shown = LinkCategories.known(link).map { "known " + $0.title } ?? "model " + ai
                print("  \(shown.padding(toLength: 16, withPad: " ", startingAt: 0)) guess \(guess.padding(toLength: 10, withPad: " ", startingAt: 0)) \(link.title)")
            }
            let lines = card.log.map(\.text)
            let summaryStart = Date()
            let summary = await OnDeviceAI.shared.summarize(app: card.name, lines: lines)
            print(String(format: "== Since you looked (%.1f s)", Date().timeIntervalSince(summaryStart)))
            lines.forEach { print("  - \($0)") }
            print("  summary: \(summary ?? "nil")")
            let today = TodayBrief.input(model.orderedCards)
            let briefStart = Date()
            let brief = await OnDeviceAI.shared.brief(needsYou: today.needsYou, done: today.done)
            print(String(format: "== Today's brief (%.1f s)", Date().timeIntervalSince(briefStart)))
            today.needsYou.forEach { print("  you: \($0)") }
            today.done.forEach { print("  done: \($0)") }
            print("  brief: \(brief ?? "nil")")
        }
        print("AICHECK DONE")
        exit(0)
    }
}
#endif
