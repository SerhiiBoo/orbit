#if DEBUG
import AppKit
import OrbitCore

/// `-seed -keysCheck`: the Keys code on the seed repo and throwaway Keychain items. Prints PASS/FAIL
/// lines with names only, then removes the sample items and quits. Never reaches Supabase.
@MainActor
enum KeysCheck {
    static func run(_ model: AppModel) -> Never {
        let repo = SeedFolder.repos.appending(path: "vivi")
        var results: [(name: String, ok: Bool)] = []
        do {
            let ignore = "supabase/functions/.env\ncheck/.env\ncheck/new.env\ncheck/Secrets.xcconfig\n"
            try Data(ignore.utf8).write(to: repo.appending(path: ".gitignore"))
        } catch {
            print("FAIL could not write the seed .gitignore")
        }
        results += KeySelfCheck.run(scratchRepo: repo)
        results += flow(model, repo: repo)
        let vivi = URL(filePath: NSHomeDirectory()).appending(path: "code/Workspace/AI-projects/Vivi")
        if case .success(let manifest)? = KeyBook.manifest(repo: vivi.path(percentEncoded: false)) {
            // Agents add keys to it, so only check that it parses and isn't empty.
            results.append(("Vivi secrets.yml parses, \(manifest.keys.count) keys", !manifest.keys.isEmpty))
        } else {
            results.append(("Vivi secrets.yml parses", false))
        }
        SeedKeys.clear()
        for result in results { print("\(result.ok ? "PASS" : "FAIL") \(result.name)") }
        let failed = results.filter { !$0.ok }.count
        print(failed == 0 ? "Keys check: all \(results.count) passed" : "Keys check: \(failed) of \(results.count) failed")
        exit(failed == 0 ? 0 : 1)
    }

    /// Store, approve and push through the model, on the seed repo's env file only.
    private static func flow(_ model: AppModel, repo: URL) -> [(String, Bool)] {
        var results: [(String, Bool)] = []
        guard let card = model.card("vivi") else { return [("seed Vivi card", false)] }
        Snapshot.pump(timeout: 10) { await model.keys.load(card) }
        let keys = model.keys.keys(card.id)
        results.append(("seed: 8 keys", keys?.rows.count == 8))
        results.append(("seed: 3 missing", keys?.missing == 3))
        results.append(("seed: territory secret out of date", keys?.rows.first { $0.spec.name == "TERRITORY_PUSH_SECRET" }?.status == .outdated))
        results.append(("seed: 4 pushed", keys?.rows.filter { $0.status == .pushed }.count == 4))

        let apnsWarning = keys?.rows.first { $0.spec.name == "APNS_KEY_ID" }?.warning(now: Clock.now)
        results.append(("seed: missing and expiring together", keys?.missing == 3 && apnsWarning == .soon(days: 12)))
        let flags = model.headsUp(card).map(\.id)
        results.append(("seed: missing flag comes first, expiry flag is there too", flags.first == "keys" && flags.contains("keys-expiry")))

        guard let resend = keys?.rows.first(where: { $0.spec.name == "RESEND_API_KEY" })?.spec else {
            return results + [("seed: RESEND_API_KEY listed", false)]
        }
        let value = "re_check_\(UUID().uuidString)"
        Snapshot.pump(timeout: 10) { await model.keys.store(value, for: resend, card: card) }
        let stored = model.keys.keys(card.id)?.rows.first { $0.spec.name == "RESEND_API_KEY" }
        results.append(("store: status set", stored?.status == .set))

        results.append(("push: asks first", model.keys.needsApproval(card)))
        model.keys.requestPush(card, names: ["RESEND_API_KEY"])
        results.append(("push: waits for approval", model.keys.pendingApproval?.cardID == card.id))
        model.keys.approveAndPush(card)
        Snapshot.pump(timeout: 20) {
            while model.keys.keys(card.id)?.busy != nil || model.keys.keys(card.id)?.outcome == nil {
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
        results.append(("push: approved for this plan", !model.keys.needsApproval(card)))
        let env = KeyFilesProbe.value("RESEND_API_KEY", in: repo.appending(path: "supabase/functions/.env"))
        results.append(("push: env file holds the value", env.map(KeyVault.sha256) == KeyVault.sha256(value)))
        let target = model.keys.keys(card.id)?.rows.first { $0.spec.name == "RESEND_API_KEY" }?.targets
            .first { if case .envFile = $0.target { true } else { false } }
        results.append(("push: env target matches", target?.state == .matches))
        let outcome = model.keys.keys(card.id)?.outcome
        results.append(("push: seed run says Supabase wasn't sent", outcome?.ok == false
            && outcome?.failures["RESEND_API_KEY"]?.contains("seed") == true))
        results.append(("push: sample pushed keys stay pushed", model.keys.keys(card.id)?.rows.first { $0.spec.name == "APNS_KEY_ID" }?.status == .pushed))

        let status = (try? String(contentsOf: KeyStatusFile.url(cards: model.store.folder, app: card.id), encoding: .utf8)) ?? ""
        results.append(("status file: written", status.contains("\"RESEND_API_KEY\" : \"set\"")))
        results.append(("status file: no values", !status.contains(value) && !status.contains("seed-territory")))
        let defaults = model.defaults.dictionaryRepresentation().description
        results.append(("defaults: no values", !defaults.contains(value)))
        return results
    }
}

/// Reads one line of a .env through the same rules as the push.
private enum KeyFilesProbe {
    static func value(_ key: String, in url: URL) -> String? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        for line in text.components(separatedBy: "\n") where line.hasPrefix(key + "=") {
            let raw = String(line.dropFirst(key.count + 1))
            return raw.count >= 2 && raw.hasPrefix("\"") && raw.hasSuffix("\"") ? String(raw.dropFirst().dropLast()) : raw
        }
        return nil
    }
}
#endif
