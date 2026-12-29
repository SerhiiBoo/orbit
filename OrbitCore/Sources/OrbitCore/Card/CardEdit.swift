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
    /// Adds the link and takes the pin off the links `drop`, or changes nothing when its address is already there.
    case addLink(CardLink, drop: [URL] = [])
    case setPinned(url: URL, Bool)
    /// Pins the link `pin` and takes the pin off the links `drop`, or changes nothing when `pin` isn't
    /// there or is pinned already.
    case replacePins(drop: [URL], pin: URL)
    /// Link lines in this order; links not listed keep their order after the listed ones.
    case setLinkOrder([URL])
    /// A new price from `from` on; the old price becomes `<old> to <from>`. A `from` on or before
    /// the current price's own start corrects that price instead.
    case changePrice(service: String, Price, from: Month)
    case setStart(service: String, Month)
    case stopService(service: String, Month)
    case addService(ServiceLine)
    /// Adds or removes a shared service id in the front matter's `shared:` list.
    case setShared(id: String, uses: Bool)
    case setNotes([String])
}
