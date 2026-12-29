import Foundation

public enum CardStoreError: Error, Equatable {
    /// The edit changed nothing: its step, link or service isn't in the file.
    case notFound
    /// The edit changed nothing: the file already has that value.
    case unchanged
    /// The new step title is already an open step's title.
    case duplicateTitle
    /// The new link's address is already on the card.
    case duplicateLink
    /// A bill key that is empty, padded with spaces, or holds a tab or line break.
    case invalidBillKey
}
