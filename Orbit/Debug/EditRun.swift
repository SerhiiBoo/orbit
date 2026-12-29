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
        let swapped = EditRunFlag()
        Snapshot.pump(timeout: 10) {
            await model.addStep(id, title: "Check the store build on both phones", owner: .agents)
            await model.addStep(id, title: "Write the 1.0 release notes", owner: .agents)
            belowCap.value = model.panel != .cap("Write the 1.0 release notes") && model.editError == nil
                && model.card(id)?.openSteps.count == 12
            await model.addStep(id, title: "Ask Apple about DSA trader status", owner: .you)
            capOpened.value = model.panel == .cap("Ask Apple about DSA trader status")
            await model.resolveCap(id, newTitle: "Ask Apple about DSA trader status", choice: .merge(into: "Fill the App Review contact"))
            await model.toggleStep(id, title: "Personal-data reductions (server migration + app build)")
            let losing = model.card(id).map(model.pinsLosing)?.map(\.title) ?? []
            print("   7th pin replaces: \(losing.joined(separator: ", "))")
            if let guidelines = URL(string: "https://developer.apple.com/app-store/review/guidelines/") {
                await model.addLink(id, CardLink(title: "App Review Guidelines", url: guidelines, pinned: true))
            }
            await model.edit(id, .changePrice(service: "Supabase", .monthly(30), from: RoundTrip.month("2026-05")))
            swapped.value = await swapPins(model, id)
            await model.renameService(id, from: "Supabase", to: "Supabase EU")
            if let news = URL(string: "https://example.com/news") {
                await model.addLink("overfull", CardLink(title: "News", url: news, pinned: true))
            }
        }
        let overfull = model.card("overfull")?.links.filter(\.pinned).map(\.title) ?? []
        check(overfull == ["GitHub", "App Store Connect", "Supabase", "Cloudflare", "Resend", "News"],
              "a pinned link added over 9 pins is the sixth shown: \(overfull.joined(separator: ", "))")
        check(swapped.value, "a 7th pin from the menu takes the sixth's place in one write; unpinning frees one")
        check(model.card(id)?.services.first?.name == "Supabase EU"
              && model.store.bills[id]?.filter { $0.key == "Supabase EU" }.count == 3, "Supabase renamed with its 3 bills")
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

    /// Pins Resend over six pins, unpins Business, then pins PostHog into the free place.
    private static func swapPins(_ model: AppModel, _ id: String) async -> Bool {
        guard let resend = URL(string: "https://resend.com"), let posthog = URL(string: "https://eu.posthog.com"),
              let business = URL(string: "https://appstoreconnect.apple.com/business") else { return false }
        func pinned() -> [URL] { model.card(id)?.links.filter(\.pinned).map(\.url) ?? [] }
        let losing = model.card(id).map(model.pinsLosing)?.map(\.url) ?? []
        await model.setPinned(id, url: resend, true)
        let replaced = pinned().count == 6 && pinned().contains(resend) && losing.count == 1 && !losing.contains(where: pinned().contains)
        await model.setPinned(id, url: business, false)
        let freed = pinned().count == 5 && !pinned().contains(business)
        await model.setPinned(id, url: posthog, true)
        return replaced && freed && pinned().count == 6 && pinned().contains(posthog) && pinned().contains(resend)
    }
}

@MainActor
private final class EditRunFlag {
    var value = false
}
#endif
