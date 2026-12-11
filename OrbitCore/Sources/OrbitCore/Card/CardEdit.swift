import Foundation

/// One change Orbit makes to a card file. Steps are found by exact title, first match.
public enum CardEdit: Sendable, Equatable {
    case toggleStep(title: String)
    case addStep(title: String, owner: Owner)
    case dropStep(title: String)
    /// Adds `newTitle` as a note line under the step `into`.
    case mergeStep(newTitle: String, into: String)
    case moveStep(title: String, toOpenIndex: Int)
    case setStepOwner(title: String, Owner)
    case setStepNote(title: String, String?)
    case setStepLink(title: String, URL?)
    case addLink(CardLink)
    case setPinned(url: URL, Bool)
    case setPrice(service: String, Price)
    case addService(ServiceLine)
    case setNotes([String])
}
