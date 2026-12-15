import Foundation

/// A key's place on the Keys list.
public enum KeyStatus: String, Sendable, Codable {
    /// No value yet.
    case missing
    /// A value, not yet at every target.
    case set
    /// Every target holds the current value.
    case pushed
    /// A target holds an older value.
    case outdated
}

/// What one target holds, compared with the value in the Keychain.
public enum TargetState: Sendable, Equatable {
    /// Not checked yet.
    case unknown
    case missing
    case matches
    case differs
    /// Present, but there is no way to tell which value (a Vault entry made outside Orbit).
    case present
}

public struct KeyRow: Sendable, Identifiable, Equatable {
    public var spec: KeySpec
    /// SHA-256 of the value; nil when there is none.
    public var fingerprint: String?
    public var targets: [(target: KeyTarget, state: TargetState)]
    public var status: KeyStatus

    public var id: String { spec.name }

    public static func == (lhs: KeyRow, rhs: KeyRow) -> Bool {
        lhs.spec == rhs.spec && lhs.fingerprint == rhs.fingerprint && lhs.status == rhs.status
            && lhs.targets.map(\.target) == rhs.targets.map(\.target) && lhs.targets.map(\.state) == rhs.targets.map(\.state)
    }
}

/// What the targets held at the last check: SHA-256 per slot (`""` = there, value unknown).
public struct KeyRemote: Codable, Sendable, Equatable {
    public var digests: [String: String] = [:]
    /// Slots that couldn't be read, with the reason.
    public var errors: [String: String] = [:]
    public var checked: Date?

    public init() {}
}

extension KeyTarget {
    /// One key at one target.
    public func slot(_ keyName: String) -> String { "\(id)|\(keyName)" }
}

/// One app's keys: its manifest, its Keychain items and its targets.
public struct KeyBook: Sendable {
    public let app: String
    public let repo: String
    public let manifest: KeyManifest
    public let vault: KeyVault

    public init(app: String, repo: String, manifest: KeyManifest, vault: KeyVault) {
        self.app = app
        self.repo = repo
        self.manifest = manifest
        self.vault = vault
    }

    /// The app's `secrets.yml`: nil when the repo has none, an error when it doesn't parse.
    public static func manifest(repo: String) -> Result<KeyManifest, KeyManifestError>? {
        let url = URL(filePath: (repo as NSString).expandingTildeInPath).appending(path: KeyManifest.fileName)
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        do {
            return .success(try KeyManifestParser.parse(text))
        } catch {
            return .failure(error)
        }
    }

    public func service(_ key: KeySpec) -> String { vault.service(app: app, key: key) }

    /// Temp files a crash left behind (they can hold values): the CLI env files and atomic-write files.
    public static func removeLeftoverTempFiles() {
        let folder = FileManager.default.temporaryDirectory
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        for name in names where name.hasPrefix(KeyFiles.tempPrefix) {
            unlink(folder.appending(path: name).path(percentEncoded: false))
        }
    }

    /// Keychain attributes only: never reads a value.
    public func fingerprint(_ key: KeySpec) -> String? {
        if key.kind == .fixed { return key.value.map(KeyVault.sha256) }
        return vault.fingerprint(service: service(key))
    }

    public func rows(remote: KeyRemote) -> [KeyRow] {
        manifest.keys.map { key in
            let fingerprint = fingerprint(key)
            let targets = key.targets.map { target -> (target: KeyTarget, state: TargetState) in
                guard let digest = remote.digests[target.slot(key.name)] else {
                    return (target, remote.checked == nil || remote.errors[target.slot(key.name)] != nil ? .unknown : .missing)
                }
                if digest.isEmpty { return (target, .present) }
                return (target, digest == fingerprint ? .matches : .differs)
            }
            return KeyRow(spec: key, fingerprint: fingerprint, targets: targets, status: status(fingerprint, targets.map(\.state)))
        }
    }

    func status(_ fingerprint: String?, _ states: [TargetState]) -> KeyStatus {
        guard fingerprint != nil else { return .missing }
        if states.contains(.differs) { return .outdated }
        return states.allSatisfy { $0 == .matches } ? .pushed : .set
    }

    // MARK: Values

    /// Stores a pasted or dropped value. File values lose trailing line breaks.
    public func store(_ value: String, for key: KeySpec) throws(KeyVaultError) {
        guard key.kind != .fixed else { throw KeyVaultError(message: "\(key.name) is fixed in secrets.yml") }
        let cleaned = key.isFile
            ? value.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .newlines)
            : value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { throw KeyVaultError(message: "the value is empty") }
        try vault.write(cleaned, service: service(key))
    }

    /// A fresh random value for a generated key.
    public func generate(_ key: KeySpec) throws(KeyVaultError) {
        guard key.kind == .generated else { throw KeyVaultError(message: "\(key.name) isn't a generated key") }
        try vault.write(try KeyVault.generate(bytes: key.bytes), service: service(key))
    }

    func value(_ key: KeySpec) -> String? {
        if key.kind == .fixed { return key.value }
        return try? vault.read(service: service(key))
    }

    // MARK: Checking

    /// Reads every target: Supabase digests, Orbit's Vault descriptions, the repo files.
    /// `online: false` reads only the repo files (seed runs, which point at no real project).
    public func check(online: Bool = true) -> KeyRemote {
        var remote = KeyRemote()
        if online {
            checkSupabase(&remote)
        } else {
            for key in manifest.keys {
                for target in key.targets where target.path == nil {
                    remote.errors[target.slot(key.name)] = "Supabase isn't asked in seed runs"
                }
            }
        }
        checkFiles(&remote)
        remote.checked = Date()
        return remote
    }

    private func checkSupabase(_ remote: inout KeyRemote) {
        let refs = Set(manifest.keys.flatMap(\.targets).compactMap { target -> String? in
            if case .supabaseSecret(let ref) = target { return ref }
            return nil
        })
        for ref in refs.sorted() {
            switch KeySupabase.secretDigests(ref: ref, repo: repo) {
            case .success(let digests):
                for key in manifest.keys {
                    let target = KeyTarget.supabaseSecret(ref: ref)
                    if key.targets.contains(target), let digest = digests[key.name] { remote.digests[target.slot(key.name)] = digest }
                }
            case .failure(let failure):
                for key in manifest.keys where key.targets.contains(.supabaseSecret(ref: ref)) {
                    remote.errors[KeyTarget.supabaseSecret(ref: ref).slot(key.name)] = failure.reason
                }
            }
        }
        let vaultRefs = Set(manifest.keys.flatMap(\.targets).compactMap { target -> String? in
            if case .supabaseVault(let ref, _) = target { return ref }
            return nil
        })
        for ref in vaultRefs.sorted() {
            let result = KeySupabase.vaultDigests(ref: ref, repo: repo)
            for key in manifest.keys {
                for target in key.targets {
                    guard case .supabaseVault(let targetRef, let name) = target, targetRef == ref else { continue }
                    switch result {
                    case .success(let entries):
                        if let entry = entries[name] { remote.digests[target.slot(key.name)] = entry ?? "" }
                    case .failure(let failure):
                        remote.errors[target.slot(key.name)] = failure.reason
                    }
                }
            }
        }
    }

    private func checkFiles(_ remote: inout KeyRemote) {
        for key in manifest.keys {
            for target in key.targets {
                guard let path = target.path else { continue }
                let format: KeyFiles.Format = if case .xcconfig = target { .xcconfig } else { .env }
                let settingKey: String = switch target {
                case .envFile(_, let name), .xcconfig(_, let name): name
                default: key.name
                }
                do {
                    let url = try KeyFiles.resolve(path, repo: repo)
                    if let value = KeyFiles.read(url, format: format)[settingKey] {
                        remote.digests[target.slot(key.name)] = KeyVault.sha256(value)
                    }
                } catch {
                    remote.errors[target.slot(key.name)] = error.reason
                }
            }
        }
    }

    // MARK: Pushing

    /// Sends each key's current value to all its targets. Returns a reason per key that failed;
    /// the values never appear in it.
    /// `online: false` writes only the repo files.
    public func push(_ names: Set<String>? = nil, online: Bool = true) -> [String: String] {
        var failures: [String: String] = [:]
        var values: [String: String] = [:]
        for key in manifest.keys where names?.contains(key.name) ?? true {
            if let value = value(key) { values[key.name] = value } else { failures[key.name] = "no value yet" }
        }
        let keys = manifest.keys.filter { values[$0.name] != nil }
        var groups: [Group: [(key: KeySpec, setting: String)]] = [:]
        for key in keys {
            for target in key.targets { groups[Group(target), default: []].append((key, Group.setting(target, key))) }
        }
        for (group, members) in groups.sorted(by: { $0.key.order < $1.key.order }) {
            if !online, !group.isFile {
                for member in members where failures[member.key.name] == nil {
                    failures[member.key.name] = "\(group.label): not sent in seed runs"
                }
                continue
            }
            let pairs = members.map { (name: $0.setting, value: values[$0.key.name] ?? "") }
            if let failure = push(group, pairs) {
                for member in members where failures[member.key.name] == nil {
                    failures[member.key.name] = "\(group.label): \(failure.reason)"
                }
            }
        }
        return failures
    }

    private func push(_ group: Group, _ pairs: [(name: String, value: String)]) -> KeyFiles.Failure? {
        switch group {
        case .secrets(let ref):
            return KeySupabase.setSecrets(pairs, ref: ref, repo: repo)
        case .vault(let ref):
            return KeySupabase.setVault(pairs, ref: ref, repo: repo)
        case .file(let path, let isXcconfig):
            guard KeyFiles.isIgnored(path, repo: repo) else { return .init(reason: "\(path) isn't git-ignored") }
            do {
                let url = try KeyFiles.resolve(path, repo: repo)
                try KeyFiles.write(pairs.map { (key: $0.name, value: $0.value) }, to: url, format: isXcconfig ? .xcconfig : .env)
                return nil
            } catch {
                return error
            }
        }
    }

    /// Targets pushed together: one CLI call per project, one write per file.
    private enum Group: Hashable {
        case secrets(String)
        case vault(String)
        case file(String, xcconfig: Bool)

        init(_ target: KeyTarget) {
            switch target {
            case .supabaseSecret(let ref): self = .secrets(ref)
            case .supabaseVault(let ref, _): self = .vault(ref)
            case .envFile(let path, _): self = .file(path, xcconfig: false)
            case .xcconfig(let path, _): self = .file(path, xcconfig: true)
            }
        }

        /// The name the value is set under at this target.
        static func setting(_ target: KeyTarget, _ key: KeySpec) -> String {
            switch target {
            case .supabaseSecret: key.name
            case .supabaseVault(_, let name): name
            case .envFile(_, let name), .xcconfig(_, let name): name
            }
        }

        var isFile: Bool {
            if case .file = self { return true }
            return false
        }

        var label: String {
            switch self {
            case .secrets: "Supabase secrets"
            case .vault: "Vault"
            case .file(let path, _): path
            }
        }

        var order: String {
            switch self {
            case .secrets(let ref): "1\(ref)"
            case .vault(let ref): "2\(ref)"
            case .file(let path, _): "3\(path)"
            }
        }
    }
}
