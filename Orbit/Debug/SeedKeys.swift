#if DEBUG
import Foundation
import OrbitCore

/// Vivi's sample keys for `-seed`: a fake `secrets.yml` in the seed repo, made-up values under the
/// `orbit-seed.` Keychain prefix, and a last check where some keys are pushed and one is out of date.
/// Nothing points at a real Supabase project.
@MainActor
enum SeedKeys {
    static let ref = "seedprojectrefabcdef"

    static let manifest = """
    supabase: \(ref)

    keys:
      - name: APNS_KEY_ID
        kind: manual
        expires: \(day(12))
        shared: apple-push
        source: https://developer.apple.com/account/resources/authkeys/list
        how: Keys › + › "Vivi push", tick APNs › Register; the Key ID is on the key's page
        targets:
          - supabase-secret
      - name: APNS_PRIVATE_KEY
        kind: manual
        file: true
        shared: apple-push
        source: https://developer.apple.com/account/resources/authkeys/list
        how: The .p8 downloaded when the key was made (only once); drop the file
        targets:
          - supabase-secret
      - name: APNS_TEAM_ID
        kind: fixed
        value: 7SVX3S6K79
        targets:
          - supabase-secret
      - name: APNS_BUNDLE_ID
        kind: fixed
        value: app.vivi
        targets:
          - supabase-secret
      - name: TERRITORY_PUSH_SECRET
        kind: generated
        bytes: 48
        targets:
          - supabase-secret
          - supabase-vault: territory_push_secret
      - name: territory_push_url
        kind: fixed
        value: https://\(ref).supabase.co/functions/v1/territory-loss-push
        targets:
          - supabase-vault: territory_push_url
      - name: RESEND_API_KEY
        kind: manual
        source: https://resend.com/api-keys
        how: Create API key › permission Sending access › domain vivipets.app
        targets:
          - supabase-secret
          - env-file: supabase/functions/.env
      - name: SEND_EMAIL_HOOK_SECRET
        kind: manual
        source: https://supabase.com/dashboard/project/\(ref)/auth/hooks
        how: Send Email hook › HTTPS › Generate secret; copy the whole v1,whsec_… value
        targets:
          - supabase-secret
          - env-file: supabase/functions/.env
    """

    /// Made-up values, so the list shows every status.
    static let values = [
        "APNS_KEY_ID": "SEEDKEY123",
        "TERRITORY_PUSH_SECRET": "seed-territory-secret-not-real",
    ]

    static func prepare(repo: URL, defaults: UserDefaults) {
        let vault = KeyVault(prefix: KeysCenter.seedPrefix)
        do {
            try Data(manifest.utf8).write(to: repo.appending(path: KeyManifest.fileName))
            try Data("supabase/functions/.env\n".utf8).write(to: repo.appending(path: ".gitignore"))
            guard case .success(let parsed) = KeyBook.manifest(repo: repo.path(percentEncoded: false)) else {
                print("SeedKeys: the sample secrets.yml doesn't parse")
                return
            }
            let book = KeyBook(app: "vivi", repo: repo.path(percentEncoded: false), manifest: parsed, vault: vault)
            for key in parsed.keys {
                try vault.delete(service: book.service(key))
                if let value = values[key.name] { try vault.write(value, service: book.service(key)) }
            }
            KeyApproval.cache(remote(book), app: "vivi", defaults: defaults)
        } catch {
            print("SeedKeys: \(error.localizedDescription)")
        }
    }

    /// APNs ids pushed; the territory secret in Supabase but an older one in Vault.
    private static func remote(_ book: KeyBook) -> KeyRemote {
        var remote = KeyRemote()
        let secret = KeyTarget.supabaseSecret(ref: ref)
        for name in ["APNS_KEY_ID", "TERRITORY_PUSH_SECRET"] {
            remote.digests[secret.slot(name)] = KeyVault.sha256(values[name] ?? "")
        }
        remote.digests[secret.slot("APNS_TEAM_ID")] = KeyVault.sha256("7SVX3S6K79")
        remote.digests[secret.slot("APNS_BUNDLE_ID")] = KeyVault.sha256("app.vivi")
        remote.digests[KeyTarget.supabaseVault(ref: ref, name: "territory_push_secret").slot("TERRITORY_PUSH_SECRET")] = KeyVault.sha256("older")
        remote.digests[KeyTarget.supabaseVault(ref: ref, name: "territory_push_url").slot("territory_push_url")] =
            KeyVault.sha256("https://\(ref).supabase.co/functions/v1/territory-loss-push")
        remote.checked = Date(timeIntervalSince1970: 1_797_400_000)
        return remote
    }

    /// Removes every sample item from the Keychain.
    static func clear() {
        guard let parsed = try? KeyManifestParser.parse(manifest) else { return }
        let vault = KeyVault(prefix: KeysCenter.seedPrefix)
        let book = KeyBook(app: "vivi", repo: "/", manifest: parsed, vault: vault)
        for key in parsed.keys { try? vault.delete(service: book.service(key)) }
        clearDated()
    }
}
#endif
