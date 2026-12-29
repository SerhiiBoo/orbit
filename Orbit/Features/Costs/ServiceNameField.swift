import OrbitCore
import SwiftUI

/// A service being renamed in its row: Enter saves, Escape cancels. A name that can't be used says why
/// under the field, which stays open.
struct ServiceNameField: View {
    @Environment(AppModel.self) private var model
    let name: String
    /// The card the service is on; `shared` for shared services.
    let cardID: String
    let onClose: () -> Void
    @State private var text: String
    @FocusState private var focused: Bool

    init(name: String, cardID: String, onClose: @escaping () -> Void) {
        self.name = name
        self.cardID = cardID
        self.onClose = onClose
        // A debug route can open the field with another name typed; `draft` is nil in Release.
        _text = State(initialValue: LaunchOptions.current.draft ?? name)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            TextField("Service", text: $text)
                .textFieldStyle(.roundedBorder)
                .font(Theme.plain(12))
                .focused($focused)
                .onSubmit(save)
                .onExitCommand(perform: onClose)
            if let problem {
                Text(problem.words(old: name, new: cleaned))
                    .font(Theme.plain(10.5)).foregroundStyle(Theme.notice)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { focused = true }
    }

    private var cleaned: String { ServiceRename.cleaned(text) }

    private var problem: ServiceRename.Problem? {
        guard cleaned != name, let card = model.card(cardID) else { return nil }
        // Shared bills are logged by id, so the name never meets them.
        let bills = cardID == OrbitFiles.sharedID ? [] : model.store.bills[cardID] ?? []
        return ServiceRename.problem(name, to: cleaned, on: card, bills: bills)
    }

    private func save() {
        guard problem == nil else { return }
        let typed = text
        onClose()
        Task { await model.renameService(cardID, from: name, to: typed) }
    }
}

extension ServiceRename.Problem {
    func words(old: String, new: String) -> String {
        switch self {
        case .empty: "Type a name."
        case .unusable: "Leave out “·” and “`” in this name."
        case .taken: "“\(new)” is already a service here."
        case .twice: "Two services here are called “\(old)”. Rename one of them in Obsidian."
        case .bothBilled: "There are already bills logged under “\(new)”."
        case .notFound: "The card changed before this could be saved. Look again and retry."
        case .unfinished: "The bills now say “\(new)”, but the service is still “\(old)”. Rename it to “\(new)” again to finish."
        }
    }
}
