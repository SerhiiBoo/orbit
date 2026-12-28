import Foundation

/// An app's `secrets.yml`: the keys it needs and where each one goes. It never holds a secret value;
/// only `fixed` keys carry one, and those are ids and URLs.
public struct KeyManifest: Equatable, Sendable {
    /// The Supabase project ref used by `supabase-secret` and `supabase-vault` targets.
    public var supabase: String?
    public var keys: [KeySpec]

    public init(supabase: String? = nil, keys: [KeySpec]) {
        self.supabase = supabase
        self.keys = keys
    }

    public static let fileName = "secrets.yml"
}

public struct KeySpec: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable {
        /// Made on a website and pasted or dropped in Orbit.
        case manual
        /// Orbit makes a random value.
        case generated
        /// Not secret: the value is written in the manifest.
        case fixed
    }

    public var name: String
    public var kind: Kind
    public var targets: [KeyTarget]
    public var source: URL?
    public var how: String?
    /// The value of a `fixed` key.
    public var value: String?
    /// Random bytes for a `generated` key, base64url encoded.
    public var bytes: Int
    /// The value is a dropped file (a .p8).
    public var isFile: Bool
    /// Keys with the same group and name keep one value for every app.
    public var shared: String?
    /// The last day the key works, when `secrets.yml` gives one.
    public var expires: KeyExpiry?

    public var id: String { name }

    public init(
        name: String, kind: Kind, targets: [KeyTarget], source: URL? = nil, how: String? = nil,
        value: String? = nil, bytes: Int = 48, isFile: Bool = false, shared: String? = nil, expires: KeyExpiry? = nil
    ) {
        self.name = name
        self.kind = kind
        self.targets = targets
        self.source = source
        self.how = how
        self.value = value
        self.bytes = bytes
        self.isFile = isFile
        self.shared = shared
        self.expires = expires
    }
}

/// Where a key's value goes.
public enum KeyTarget: Hashable, Sendable {
    /// An Edge Function secret with the key's name.
    case supabaseSecret(ref: String)
    case supabaseVault(ref: String, name: String)
    /// A `NAME="value"` line in a git-ignored file of the repo.
    case envFile(path: String, key: String)
    /// A `NAME = value` line in a git-ignored xcconfig of the repo.
    case xcconfig(path: String, key: String)

    /// Stable id, used for approvals and push records.
    public var id: String {
        switch self {
        case .supabaseSecret(let ref): "supabase-secret:\(ref)"
        case .supabaseVault(let ref, let name): "supabase-vault:\(ref)/\(name)"
        case .envFile(let path, let key): "env-file:\(path)#\(key)"
        case .xcconfig(let path, let key): "xcconfig:\(path)#\(key)"
        }
    }

    /// Short words for the Keys list: "Supabase", "Vault · territory_push_secret", "supabase/functions/.env".
    public var label: String {
        switch self {
        case .supabaseSecret: "Supabase secret"
        case .supabaseVault(_, let name): "Vault · \(name)"
        case .envFile(let path, _): path
        case .xcconfig(let path, let key): "\(path) · \(key)"
        }
    }

    /// The repo file this target writes, if any.
    public var path: String? {
        switch self {
        case .envFile(let path, _), .xcconfig(let path, _): path
        case .supabaseSecret, .supabaseVault: nil
        }
    }
}

public struct KeyManifestError: Error, Equatable, LocalizedError, Sendable {
    public var line: Int?
    public var message: String

    public init(line: Int?, _ message: String) {
        self.line = line
        self.message = message
    }

    public var errorDescription: String? {
        line.map { "secrets.yml line \($0): \(message)" } ?? "secrets.yml: \(message)"
    }
}
