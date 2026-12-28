#if DEBUG
import AppKit
import OrbitCore

/// `-seed -editRun`: makes the page edits through the model (the paths the UI uses) on the
/// scratch seed copy, then prints the diff and the resulting Vivi card. Never touches `~/brain`.
@MainActor
enum EditRun {
    static func run(_ model: AppModel) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let id = "vivi"
        let file = model.store.fileURL(id)
        let before = RoundTrip.read(file)
        print("== Edit run on \(file.path())")
        var ok = true
        func check(_ passed: Bool, _ label: String) {
            ok = ok && passed
            print("\(passed ? "OK" : "FAIL") \(label)")
        }

        // Vivi has 10 open: the 11th and 12th go in, the 13th opens the cap sheet, then Merge into.
        let open = model.card(id)?.openSteps.count ?? 0
        let belowCap = EditRunFlag()
        let capOpened = EditRunFlag()
        Snapshot.pump(timeout: 10) {
            await model.addStep(id, title: "Check the store build on both phones", owner: .agents)
            await model.addStep(id, title: "Write the 1.0 release notes", owner: .agents)
            belowCap.value = model.panel != .cap("Write the 1.0 release notes") && model.editError == nil
                && model.card(id)?.openSteps.count == 12
            await model.addStep(id, title: "Ask Apple about DSA trader status", owner: .you)
            capOpened.value = model.panel == .cap("Ask Apple about DSA trader status")
            await model.resolveCap(id, newTitle: "Ask Apple about DSA trader status", choice: .merge(into: "Fill the App Review contact"))
            await model.toggleStep(id, title: "Personal-data reductions (server migration + app build)")
            let losing = model.card(id).flatMap(model.pinLosing)
            print("   7th pin replaces: \(losing?.title ?? "none")")
            if let guidelines = URL(string: "https://developer.apple.com/app-store/review/guidelines/") {
                await model.addLink(id, CardLink(title: "App Review Guidelines", url: guidelines, pinned: true))
            }
            await model.edit(id, .changePrice(service: "Supabase", .monthly(30), from: RoundTrip.month("2026-05")))
        }
        check(open == 10 && belowCap.value, "11th and 12th steps go in without the cap sheet (\(open) open before)")
        check(capOpened.value, "13th step opens the cap sheet")

        let after = RoundTrip.read(file)
        let card = CardParser.parse(after, id: id)
        check(card.openSteps.count == 11, "11 open after merge and tick (merge adds no step)")
        check(card.links.filter(\.pinned).count == 6, "still 6 pins after pinning a 7th")
        check(model.editError == nil, "no edit error (\(model.editError ?? "-"))")
        print("--- diff (L = line number)")
        RoundTrip.diffLines(before, after).forEach { print("   \($0)") }
        print("--- \(file.lastPathComponent)")
        print(after, terminator: "")
        print("--- end")
        print(ok ? "EDIT RUN PASSED" : "EDIT RUN FAILED")
        exit(ok ? 0 : 1)
    }
}

@MainActor
private final class EditRunFlag {
    var value = false
}
#endif
