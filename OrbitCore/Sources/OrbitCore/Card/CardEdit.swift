import Foundation

/// One change Orbit makes to a card file. Steps are found by exact title, first match.
public enum CardEdit: Sendable, Equatable {
    case toggleStep(title: String)
    case addStep(title: String, owner: Owner)
    case dropStep(title: String)
    /// Drops the open step `drop` and adds `add`, or changes nothing when the add would be refused.
    case replaceStep(drop: String, add: String, owner: Owner)
    /// Drops the open step `drop` and reopens the done step `reopen`, or changes nothing.
    case reopenStep(drop: String, reopen: String)
    /// Adds `newTitle` as a note line under the step `into`.
    case mergeStep(newTitle: String, into: String)
    case moveStep(title: String, toOpenIndex: Int)
    case setStepOwner(title: String, Owner)
    case setStepNote(title: String, String?)
    case setStepLink(title: String, URL?)
    case addLink(CardLink)
    case setPinned(url: URL, Bool)
    /// Link lines in this order; links not listed keep their order after the listed ones.
    case setLinkOrder([URL])
    case setPrice(service: String, Price)
    case addService(ServiceLine)
    case setNotes([String])
}
