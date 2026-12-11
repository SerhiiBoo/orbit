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

        // 9th open step while Vivi has 8: the cap sheet opens, then Merge into.
        let open = model.card(id)?.openSteps.count ?? 0
        model.addStep(id, title: "Ask Apple about DSA trader status", owner: .you)
        check(open == 8 && model.panel == .cap("Ask Apple about DSA trader status"), "9th step opens the cap sheet (\(open) open)")
        model.resolveCap(id, newTitle: "Ask Apple about DSA trader status", choice: .merge(into: "Fill the App Review contact"))

        model.edit(id, .toggleStep(title: "Personal-data reductions (server migration + app build)"))

        let losing = model.card(id).flatMap(model.pinLosing)
        print("   7th pin replaces: \(losing?.title ?? "none")")
        if let guidelines = URL(string: "https://developer.apple.com/app-store/review/guidelines/") {
            model.addLink(id, CardLink(title: "App Review Guidelines", url: guidelines, pinned: true))
        }

        model.edit(id, .setPrice(service: "Supabase", .monthly(25)))

        let after = RoundTrip.read(file)
        let card = CardParser.parse(after, id: id)
        check(card.openSteps.count == 7, "7 open after merge and tick (merge adds no step)")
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
#endif
