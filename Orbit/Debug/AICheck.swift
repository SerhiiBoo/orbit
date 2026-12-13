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
            // Lines in the shape deploy tools write: version, build, branch and hash first.
            let releaseLines = [
                "1.1.1 (249) on main 06827748: calmer Today header with the walk card first",
                "1.1.1 (248) on main 3a2bc7df: bedtime day line on its own row with 3+ pets",
                "1.1.1 (246) on main 782e9dfe: Ukrainian decimal comma, shorter bedtime line, watch \"WAITING ON N\"",
            ]
            for _ in 0..<3 {
                let answer = await OnDeviceAI.shared.summarize(app: "Vivi", lines: releaseLines)
                print("  release summary: \(answer ?? "nil")")
            }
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
