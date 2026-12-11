import Foundation

/// A card's command runs only after Serhii approved that exact `run` text.
/// A changed text no longer matches, so it asks again.
public enum ActionApproval {
    public static func key(cardID: String, actionID: String) -> String {
        "orbit.approved.\(cardID).\(actionID)"
    }

    public static func isApproved(cardID: String, action: CardAction, defaults: UserDefaults) -> Bool {
        defaults.string(forKey: key(cardID: cardID, actionID: action.id)) == action.run
    }

    public static func approve(cardID: String, action: CardAction, defaults: UserDefaults) {
        defaults.set(action.run, forKey: key(cardID: cardID, actionID: action.id))
    }
}
