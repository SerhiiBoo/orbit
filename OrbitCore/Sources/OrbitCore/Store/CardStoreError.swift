import Foundation

public enum CardStoreError: Error, Equatable {
    /// The edit changed nothing: its step, link or service isn't in the file, or it already has that value.
    case notFound
    /// The new step title is already an open step's title.
    case duplicateTitle
}
