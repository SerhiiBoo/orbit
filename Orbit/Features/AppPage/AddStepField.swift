import OrbitCore
import SwiftUI

/// "+ Add step", which opens an inline field with the you/agents switch. Enter adds the step;
/// at 12 open steps it asks which step to drop or merge first.
struct AddStepField: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var owner: Owner = .you
    @FocusState private var focused: Bool

    static let scrollID = "add-step-field"

    var body: some View {
        if model.panel == .addStep {
            field
        } else {
            Button {
                model.draft = ""
                model.panel = .addStep
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("Add step")
                }
                .font(Theme.plain(12, .medium))
                .foregroundStyle(Theme.faint)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pointer)
            .padding(.top, 4)
        }
    }

    private var field: some View {
        @Bindable var model = model
        let atCap = card.openSteps.count >= Card.maxOpenSteps
        return VStack(alignment: .leading, spacing: 10) {
            TextField("New step", text: $model.draft)
                .textFieldStyle(.plain)
                .font(Theme.plain(14))
                .focused($focused)
                .onSubmit { Task { await model.addStep(card.id, title: model.draft, owner: owner) } }
                .onExitCommand { model.panel = nil }
            HStack(spacing: 6) {
                OwnerSwitch(owner: $owner)
                Spacer()
                Text("↩ add").font(Theme.plain(11, .semibold)).foregroundStyle(Theme.faint)
            }
            if atCap {
                Text("\(Card.maxOpenSteps) open is the limit: adding this asks you which step to drop or merge.")
                    .font(Theme.plain(11))
                    .foregroundStyle(Theme.notice)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.ink.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.ink.opacity(0.35)))
        .padding(.top, 8)
        .id(AddStepField.scrollID)
        .onAppear { focused = true }
    }
}
