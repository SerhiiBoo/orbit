#if DEBUG
import Foundation
import OrbitCore

/// Sample keys with `expires:` dates: Postboard has everything pushed and one key running out,
/// Attiko has an expired one and a date that can't be read. Dates follow `-now`.
extension SeedKeys {
    static let dated: [String: String] = [
        "postboard": """
        keys:
          - name: THREADS_ACCESS_TOKEN
            kind: manual
            source: https://developers.facebook.com/apps
            how: Threads app › Use cases › User token generator; lasts 60 days
            expires: \(day(12))
            targets:
              - xcconfig: Config/Secrets.xcconfig
          - name: LINKEDIN_CLIENT_SECRET
            kind: manual
            source: https://www.linkedin.com/developers/apps
            expires: \(day(240))
            targets:
              - xcconfig: Config/Secrets.xcconfig
          - name: X_CLIENT_ID
            kind: fixed
            value: seed-x-client
            targets:
              - xcconfig: Config/Secrets.xcconfig
        """,
        "attiko": """
        keys:
          - name: DEVELOPER_ID_CERT
            kind: manual
            source: https://developer.apple.com/account/resources/certificates/list
            how: Certificates › + › Developer ID Application
            expires: \(day(-3))
            targets:
              - env-file: .env.release
          - name: GITHUB_RELEASE_TOKEN
            kind: manual
            source: https://github.com/settings/tokens
            expires: next spring
            targets:
              - env-file: .env.release
        """,
    ]

    static func day(_ offset: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: offset, to: Clock.now) ?? Clock.now
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func prepareDated(repos: URL, defaults: UserDefaults) {
        let vault = KeyVault(prefix: KeysCenter.seedPrefix)
        for (app, text) in dated {
            let repo = repos.appending(path: app)
            do {
                try Data(text.utf8).write(to: repo.appending(path: KeyManifest.fileName))
                let book = KeyBook(app: app, repo: repo.path(percentEncoded: false), manifest: try KeyManifestParser.parse(text), vault: vault)
                var remote = KeyRemote()
                for key in book.manifest.keys {
                    let value = key.value ?? "seed-\(key.name)-not-real"
                    if key.kind != .fixed { try vault.write(value, service: book.service(key)) }
                    for target in key.targets { remote.digests[target.slot(key.name)] = KeyVault.sha256(value) }
                }
                remote.checked = Date(timeIntervalSince1970: 1_797_400_000)
                KeyApproval.cache(remote, app: app, defaults: defaults)
            } catch {
                print("SeedKeys \(app): \(error.localizedDescription)")
            }
        }
    }

    static func clearDated() {
        let vault = KeyVault(prefix: KeysCenter.seedPrefix)
        for (app, text) in dated {
            guard let parsed = try? KeyManifestParser.parse(text) else { continue }
            let book = KeyBook(app: app, repo: "/", manifest: parsed, vault: vault)
            for key in parsed.keys { try? vault.delete(service: book.service(key)) }
        }
    }
}
#endif
