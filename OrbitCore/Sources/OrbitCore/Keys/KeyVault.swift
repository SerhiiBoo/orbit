import CryptoKit
import Foundation
import Security

/// Secret values in the macOS login Keychain: one generic password per app and key, service
/// `orbit.<app>.<NAME>` (shared keys: `orbit.shared.<group>.<NAME>`). Each item also keeps the
/// SHA-256 of its value in its generic attribute, so status checks never read the value.
public struct KeyVault: Sendable {
    /// `orbit` for real keys; checks and `-seed` runs use another prefix so they never touch them.
    public let prefix: String

    public init(prefix: String = "orbit") {
        self.prefix = prefix
    }

    public static let account = "orbit"

    public func service(app: String, key: KeySpec) -> String {
        if let group = key.shared { return "\(prefix).shared.\(group).\(key.name)" }
        return "\(prefix).\(app).\(key.name)"
    }

    /// The SHA-256 (hex) of the stored value, read from the item's attributes; nil when there is no item.
    public func fingerprint(service: String) -> String? {
        var query = base(service)
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let attributes = result as? [String: Any] else { return nil }
        if let data = attributes[kSecAttrGeneric as String] as? Data, !data.isEmpty {
            return String(decoding: data, as: UTF8.self)
        }
        // An item made outside Orbit has no stored hash: read the value once and keep its hash on
        // the item, so later checks don't read (or prompt) again.
        guard let value = try? read(service: service) else { return nil }
        let hash = KeyVault.sha256(value)
        let update: [String: Any] = [kSecAttrGeneric as String: Data(hash.utf8)]
        _ = SecItemUpdate(base(service) as CFDictionary, update as CFDictionary)
        return hash
    }

    public func read(service: String) throws(KeyVaultError) -> String {
        var query = base(service)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { throw KeyVaultError(status) }
        guard let text = String(data: data, encoding: .utf8) else { throw KeyVaultError(message: "the stored value isn't text") }
        return text
    }

    /// Adds or replaces the value.
    public func write(_ value: String, service: String) throws(KeyVaultError) {
        let data = Data(value.utf8)
        let hash = Data(KeyVault.sha256(value).utf8)
        let update: [String: Any] = [kSecValueData as String: data, kSecAttrGeneric as String: hash]
        let status = SecItemUpdate(base(service) as CFDictionary, update as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw KeyVaultError(status) }
        var add = base(service)
        add[kSecValueData as String] = data
        add[kSecAttrGeneric as String] = hash
        add[kSecAttrLabel as String] = service
        add[kSecAttrDescription as String] = "Orbit key"
        let added = SecItemAdd(add as CFDictionary, nil)
        guard added == errSecSuccess else { throw KeyVaultError(added) }
    }

    public func delete(service: String) throws(KeyVaultError) {
        let status = SecItemDelete(base(service) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeyVaultError(status) }
    }

    private func base(_ service: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: KeyVault.account,
        ]
    }

    public static func sha256(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// `bytes` random bytes, base64url without padding.
    public static func generate(bytes: Int) throws(KeyVaultError) -> String {
        var buffer = [UInt8](repeating: 0, count: bytes)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes, &buffer)
        guard status == errSecSuccess else { throw KeyVaultError(status) }
        return Data(buffer).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

public struct KeyVaultError: Error, LocalizedError, Sendable {
    public let message: String

    public init(message: String) {
        self.message = message
    }

    init(_ status: OSStatus) {
        let text = SecCopyErrorMessageString(status, nil) as String? ?? "error \(status)"
        message = "Keychain: \(text)"
    }

    public var errorDescription: String? { message }
}
