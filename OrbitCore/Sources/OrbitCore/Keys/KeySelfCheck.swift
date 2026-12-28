#if DEBUG
import Foundation

/// Checks for the Keys code that need its internals: the manifest guard, Keychain round trip under a
/// throwaway prefix, file writes in a scratch repo, scrubbing. Prints names and PASS/FAIL, never values.
public enum KeySelfCheck {
    public static func run(scratchRepo: URL) -> [(name: String, ok: Bool)] {
        var results: [(String, Bool)] = []
        func check(_ name: String, _ ok: Bool) { results.append((name, ok)) }
        manifestChecks(check)
        expiryChecks(check)
        expiryFileChecks(scratchRepo, check)
        keychainChecks(check)
        fileChecks(scratchRepo, check)
        scrubChecks(check)
        return results
    }

    private static func manifestChecks(_ check: (String, Bool) -> Void) {
        let good = """
        supabase: abcdefghijklmnopqrst
        keys:
          - name: GOOD
            kind: manual
            targets:
              - supabase-secret
              - env-file: a/.env
        """
        check("manifest: good one parses", (try? KeyManifestParser.parse(good))?.keys.count == 1)
        let bad: [(String, String)] = [
            ("value on a manual key", "keys:\n  - name: A\n    kind: manual\n    value: x\n    targets:\n      - env-file: a.env"),
            ("path with ..", "keys:\n  - name: A\n    kind: manual\n    targets:\n      - env-file: ../a.env"),
            ("absolute path", "keys:\n  - name: A\n    kind: manual\n    targets:\n      - env-file: /etc/a.env"),
            ("path into .git", "keys:\n  - name: A\n    kind: manual\n    targets:\n      - env-file: .git/config"),
            ("home path", "keys:\n  - name: A\n    kind: manual\n    targets:\n      - xcconfig: ~/a.xcconfig"),
            ("unknown target", "keys:\n  - name: A\n    kind: manual\n    targets:\n      - s3: bucket"),
            ("unknown field", "keys:\n  - name: A\n    kind: manual\n    secret: x\n    targets:\n      - env-file: a.env"),
            ("tab indent", "keys:\n\t- name: A"),
            ("SUPABASE_ name", "supabase: abcdefghijklmnopqrst\nkeys:\n  - name: SUPABASE_X\n    kind: manual\n    targets:\n      - supabase-secret"),
            ("bad ref", "supabase: Bad-Ref\nkeys:\n  - name: A\n    kind: manual\n    targets:\n      - supabase-secret"),
            ("vault without ref", "keys:\n  - name: A\n    kind: manual\n    targets:\n      - supabase-vault: a"),
            ("vault name with quote", "supabase: abcdefghijklmnopqrst\nkeys:\n  - name: A\n    kind: manual\n    targets:\n      - supabase-vault: a'b"),
            ("no targets", "keys:\n  - name: A\n    kind: manual"),
            ("twice the same name", "keys:\n  - name: A\n    kind: fixed\n    value: x\n    targets:\n      - env-file: a.env\n  - name: A\n    kind: fixed\n    value: y\n    targets:\n      - env-file: a.env"),
            ("http source", "keys:\n  - name: A\n    kind: manual\n    source: http://x.com\n    targets:\n      - env-file: a.env"),
            ("path into .GIT", "keys:\n  - name: A\n    kind: manual\n    targets:\n      - env-file: .GIT/config"),
            ("two keys into one Vault entry", "supabase: abcdefghijklmnopqrst\nkeys:\n  - name: A\n    kind: manual\n    targets:\n      - supabase-vault: v\n  - name: B\n    kind: manual\n    targets:\n      - supabase-vault: v"),
            ("two keys into one xcconfig setting", "keys:\n  - name: A\n    kind: manual\n    targets:\n      - xcconfig: S.xcconfig:K\n  - name: B\n    kind: manual\n    targets:\n      - xcconfig: S.xcconfig:K"),
        ]
        let manual = (try? KeyManifestParser.parse("keys:\n  - name: A\n    kind: manual\n    targets:\n      - env-file: a.env")).map(KeyApproval.plan)
        let fixed = (try? KeyManifestParser.parse("keys:\n  - name: A\n    kind: fixed\n    value: x\n    targets:\n      - env-file: a.env")).map(KeyApproval.plan)
        let shared = (try? KeyManifestParser.parse("keys:\n  - name: A\n    kind: manual\n    shared: g\n    targets:\n      - env-file: a.env")).map(KeyApproval.plan)
        check("approval: kind change asks again", manual != nil && manual != fixed)
        check("approval: shared group change asks again", manual != nil && manual != shared)
        for (name, text) in bad {
            check("manifest refuses \(name)", (try? KeyManifestParser.parse(text)) == nil)
        }
    }

    private static func dated(_ expires: String?, name: String = "A") -> String {
        "  - name: \(name)\n    kind: manual\n" + (expires.map { "    expires:\($0.isEmpty ? "" : " " + $0)\n" } ?? "")
            + "    targets:\n      - env-file: a.env\n"
    }

    private static func expiryChecks(_ check: (String, Bool) -> Void) {
        let zone = TimeZone(identifier: "Europe/Amsterdam") ?? .current
        func noon(_ day: String) -> Date { (try? Date(day + "T12:00:00Z", strategy: .iso8601)) ?? .distantPast }
        func key(_ expires: String?) -> KeySpec? { (try? KeyManifestParser.parse("keys:\n" + dated(expires)))?.keys.first }
        func warning(_ expires: String?, status: KeyStatus = .pushed, now: Date) -> KeyWarning? {
            key(expires).flatMap { KeyRow(spec: $0, fingerprint: nil, targets: [], status: status).warning(now: now, timeZone: zone) }
        }
        let day = "2027-03-31"
        check("expiry: no date, no warning", key(nil) != nil && warning(nil, now: noon(day)) == nil)
        check("expiry: far away, no warning", warning(day, now: noon("2026-12-13")) == nil)
        check("expiry: 31 days, no warning", warning(day, now: noon("2027-02-28")) == nil)
        // The clocks change on 2027-03-28, inside these 30 days.
        check("expiry: 30 days warns", warning(day, now: noon("2027-03-01")) == .soon(days: 30))
        check("expiry: 1 day", warning(day, now: noon("2027-03-30")) == .soon(days: 1))
        check("expiry: today still works", warning(day, now: noon(day)) == .soon(days: 0))
        check("expiry: the day after is expired", warning(day, now: noon("2027-04-01")) == .expired)
        check("expiry: quotes and a comment are fine", key("\"2027-03-31\"")?.expires == key("2027-03-31 # renew")?.expires
            && key("2027-03-31 # renew")?.expires?.text == day)
        for bad in ["2027-02-30", "31-03-2027", "2027-3-31", "2027-03-31T10:00", "next spring", "2027--03-31", ""] {
            check("expiry: \"\(bad)\" keeps the key and warns", warning(bad, now: noon("2026-01-01")) == .unreadable)
        }
        check("expiry: a missing key only says missing", warning(day, status: .missing, now: noon("2027-04-01")) == nil)
        let plain = try? KeyManifestParser.parse("keys:\n" + dated(nil))
        let withDate = try? KeyManifestParser.parse("keys:\n" + dated(day))
        check("approval: a new date doesn't ask again", plain != nil && plain.map(KeyApproval.plan) == withDate.map(KeyApproval.plan))
    }

    private static func expiryFileChecks(_ repo: URL, _ check: (String, Bool) -> Void) {
        func written(_ expires: String?) -> [String: [String: String]]? {
            guard let spec = (try? KeyManifestParser.parse("keys:\n" + dated(expires)))?.keys.first else { return nil }
            let url = KeyStatusFile.url(cards: repo, app: "expiry-check")
            defer { try? FileManager.default.removeItem(at: url) }
            KeyStatusFile.write([KeyRow(spec: spec, fingerprint: nil, targets: [], status: .pushed)], cards: repo, app: "expiry-check")
            return (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([String: [String: String]].self, from: $0) }
        }
        check("status file: no dates, no expires", written(nil) == ["keys": ["A": "pushed"]])
        check("status file: carries the date", written("2027-03-31") == ["keys": ["A": "pushed"], "expires": ["A": "2027-03-31"]])
        check("status file: says a bad date is unreadable", written("soon")?["expires"] == ["A": "unreadable"])
    }

    private static func keychainChecks(_ check: (String, Bool) -> Void) {
        let vault = KeyVault(prefix: "orbit-check")
        let service = "orbit-check.throwaway.\(UUID().uuidString)"
        let first = "throwaway-\(UUID().uuidString)"
        let second = "throwaway-\(UUID().uuidString)"
        check("keychain: nothing before", vault.fingerprint(service: service) == nil)
        check("keychain: write", (try? vault.write(first, service: service)) != nil)
        check("keychain: hash without reading", vault.fingerprint(service: service) == KeyVault.sha256(first))
        check("keychain: read back", (try? vault.read(service: service)) == first)
        check("keychain: replace", (try? vault.write(second, service: service)) != nil)
        check("keychain: hash follows", vault.fingerprint(service: service) == KeyVault.sha256(second))
        check("keychain: delete", (try? vault.delete(service: service)) != nil)
        check("keychain: gone", vault.fingerprint(service: service) == nil)
        let generated = (try? KeyVault.generate(bytes: 48)) ?? ""
        check("generate: 48 bytes is 64 base64url characters", generated.count == 64
            && generated.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
        check("generate: new each time", generated != ((try? KeyVault.generate(bytes: 48)) ?? ""))
    }

    private static func fileChecks(_ repo: URL, _ check: (String, Bool) -> Void) {
        let path = repo.path(percentEncoded: false)
        let tricky = "a \"quoted\" $HOME \\ value\nsecond line"
        let env = repo.appending(path: "check/.env")
        try? FileManager.default.createDirectory(at: env.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data("# kept comment\nOTHER=1\nCHECK_KEY=old\nCHECK_KEY=older\n".utf8).write(to: env)
        let wrote = (try? KeyFiles.write([("CHECK_KEY", tricky)], to: env, format: .env)) != nil
        let text = (try? String(contentsOf: env, encoding: .utf8)) ?? ""
        check("env: write", wrote)
        check("env: other lines kept", text.hasPrefix("# kept comment\nOTHER=1\n"))
        check("env: one line for the key", text.components(separatedBy: "\n").filter { $0.hasPrefix("CHECK_KEY=") }.count == 1)
        check("env: value reads back the same", KeyFiles.read(env, format: .env)["CHECK_KEY"] == tricky)
        let mode = (try? FileManager.default.attributesOfItem(atPath: env.path(percentEncoded: false))[.posixPermissions] as? NSNumber)?.intValue
        check("env: file mode kept", mode == 0o644)
        let fresh = repo.appending(path: "check/new.env")
        try? FileManager.default.removeItem(at: fresh)
        _ = try? KeyFiles.write([("A", "b")], to: fresh, format: .env)
        let freshMode = (try? FileManager.default.attributesOfItem(atPath: fresh.path(percentEncoded: false))[.posixPermissions] as? NSNumber)?.intValue
        check("env: new file is 0600", freshMode == 0o600)

        let xcconfig = repo.appending(path: "check/Secrets.xcconfig")
        try? Data("// header\nOTHER = 1\n".utf8).write(to: xcconfig)
        _ = try? KeyFiles.write([("API_URL", "https://example.com/x")], to: xcconfig, format: .xcconfig)
        check("xcconfig: URL survives //", KeyFiles.read(xcconfig, format: .xcconfig)["API_URL"] == "https://example.com/x")
        _ = try? KeyFiles.write([("TRIPLE", "a///b")], to: xcconfig, format: .xcconfig)
        let xcText = (try? String(contentsOf: xcconfig, encoding: .utf8)) ?? ""
        check("xcconfig: no // left for Xcode to cut", !xcText.components(separatedBy: "\n").contains { $0.hasPrefix("TRIPLE") && $0.contains("//") })
        check("xcconfig: /// reads back", KeyFiles.read(xcconfig, format: .xcconfig)["TRIPLE"] == "a///b")
        check("xcconfig: refuses several lines", (try? KeyFiles.write([("A", "x\ny")], to: xcconfig, format: .xcconfig)) == nil)
        check("xcconfig: refuses $", (try? KeyFiles.write([("A", "$(HOME)")], to: xcconfig, format: .xcconfig)) == nil)
        let leftovers = ((try? FileManager.default.contentsOfDirectory(atPath: repo.appending(path: "check").path(percentEncoded: false))) ?? [])
            .filter { $0.contains("orbit") }
        check("files: no temp file left in the repo", leftovers.isEmpty)

        check("git: ignored file passes", KeyFiles.isIgnored("check/.env", repo: path))
        check("git: tracked-able file refused", !KeyFiles.isIgnored("check/open.env", repo: path))
        let outside = FileManager.default.temporaryDirectory.appending(path: "orbit-check-outside")
        try? FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let link = repo.appending(path: "check/link")
        try? FileManager.default.removeItem(at: link)
        try? FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        check("path: link out of the repo refused", (try? KeyFiles.resolve("check/link/.env", repo: path)) == nil)
        let inside = repo.appending(path: "check/inside-link")
        try? FileManager.default.removeItem(at: inside)
        try? FileManager.default.createSymbolicLink(at: inside, withDestinationURL: repo.appending(path: "check"))
        check("path: link inside the repo refused too", (try? KeyFiles.resolve("check/inside-link/.env", repo: path)) == nil)
        try? FileManager.default.removeItem(at: inside)
        try? FileManager.default.removeItem(at: link)
        try? FileManager.default.removeItem(at: outside)
    }

    private static func scrubChecks(_ check: (String, Bool) -> Void) {
        let secret = "s3cr3t-\(UUID().uuidString)\nline-two-of-the-key"
        let output = KeyProcess.Output(
            status: 1, stdout: "",
            stderr: "error: bad value \(secret) and \(Data(secret.utf8).base64EncodedString()) and \(KeyFiles.envQuoted(secret))"
        )
        let reason = KeyProcess.reason(output, hiding: [secret])
        check("scrub: value gone", !reason.contains("s3cr3t") && !reason.contains("line-two"))
        check("scrub: base64 gone", !reason.contains(Data(secret.utf8).base64EncodedString().prefix(12)))
        let sql = KeySupabase.vaultUpsert(name: "check_name", value: secret)
        check("vault SQL: value only base64", !sql.contains("s3cr3t") && sql.contains(Data(secret.utf8).base64EncodedString()))
        let plain = "Target: x\n[{\"name\": \"a\", \"description\": \"orbit sha256:ab\"}]"
        let wrapped = "{\"boundary\": \"x\", \"rows\": [{\"name\": \"a\", \"description\": null}]}"
        check("vault read: plain array answer", KeySupabase.queryRows(plain)?.first?.name == "a")
        check("vault read: rows answer", KeySupabase.queryRows(wrapped)?.first?.name == "a")
        check("vault SQL: hash in description", sql.contains(KeySupabase.descriptionPrefix + KeyVault.sha256(secret)))
    }
}
#endif
