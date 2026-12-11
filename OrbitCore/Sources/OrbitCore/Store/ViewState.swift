import CryptoKit
import Foundation

/// What Orbit remembers per card in its own UserDefaults: the hash of its own last write
/// and the hash and time of the last time Serhii opened the card.
struct ViewState {
    let defaults: UserDefaults

    static func hash(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func ownHash(_ id: String) -> String? {
        defaults.string(forKey: "orbit.ownHash.\(id)")
    }

    func setOwnHash(_ hash: String, for id: String) {
        defaults.set(hash, forKey: "orbit.ownHash.\(id)")
    }

    func opened(_ id: String) -> (hash: String, date: Date)? {
        guard let value = defaults.dictionary(forKey: "orbit.opened.\(id)"),
              let hash = value["hash"] as? String,
              let date = value["date"] as? Date else { return nil }
        return (hash, date)
    }

    func setOpened(_ id: String, hash: String, date: Date) {
        defaults.set(["hash": hash, "date": date], forKey: "orbit.opened.\(id)")
    }
}
