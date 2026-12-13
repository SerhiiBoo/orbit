import OrbitCore
import SwiftUI

/// A step opened: owner switch, note, link, Mark done, Move to Now, delete.
struct StepPopover: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let step: Step
    @State private var note: String
    @State private var linkText = ""

    init(card: Card, step: Step) {
        self.card = card
        self.step = step
        _note = State(initialValue: step.note ?? "")
    }

    var body: some View {
        let accent = Color(cardAccent: card.accent)
        PopoverContent(width: 420, padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    OwnerSwitch(owner: ownerBinding)
                    Spacer()
                    if step.done {
                        Label("Done", systemImage: "checkmark.circle.fill")
                            .font(Theme.plain(11, .semibold)).foregroundStyle(accent)
                    }
                    if step.pinned {
                        Image(systemName: "pin.fill").font(Theme.plain(11)).foregroundStyle(Theme.sub)
                        Text("set by you").font(Theme.plain(11)).foregroundStyle(Theme.sub)
                    }
                }
                Text(step.title).font(Theme.rounded(20, .semibold)).fixedSize(horizontal: false, vertical: true)
                noteField
                linkField
                HStack(spacing: 10) {
                    if step.done {
                        // For a step ticked by mistake: it goes back to the open steps.
                        Button { done() } label: { Pill(title: "Reopen", icon: "arrow.uturn.backward", filled: true, accent: accent) }
                            .buttonStyle(.pointer)
                    } else {
                        Button { done() } label: { Pill(title: "Mark done", icon: "checkmark", filled: true, accent: accent) }
                            .buttonStyle(.pointer)
                    }
                    if !step.done, card.openSteps.first?.title != step.title {
                        Button { moveToNow() } label: { Pill(title: "Move to Now", icon: "arrow.up") }
                            .buttonStyle(.pointer)
                    }
                    Spacer()
                    Button { delete() } label: {
                        Image(systemName: "trash").font(Theme.plain(13)).foregroundStyle(Theme.faint)
                    }
                    .buttonStyle(.pointer)
                    .help("Delete this step")
                }
            }
        }
        .onDisappear(perform: saveNote)
    }

    private var noteField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("NOTE").font(Theme.plain(10, .bold)).tracking(1.4).foregroundStyle(Theme.faint)
            TextField("Add a note", text: $note, axis: .vertical)
                .textFieldStyle(.plain)
                .font(Theme.plain(13))
                .foregroundStyle(Theme.strong)
                .lineLimit(1...6)
                .onSubmit(saveNote)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.ink.opacity(0.05)))
        }
    }

    private var linkField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("LINK").font(Theme.plain(10, .bold)).tracking(1.4).foregroundStyle(Theme.faint)
            if let link = step.link {
                HStack(spacing: 8) {
                    let name = StepLinkButton.name(for: link, in: card)
                    Monogram(name: name + " " + (link.host() ?? ""), size: 22)
                    SafeLinkButton(url: link) { Text(name) }
                        .buttonStyle(.pointer)
                        .font(Theme.plain(13, .medium))
                    Spacer()
                    Button { Task { await model.edit(card.id, .setStepLink(title: step.title, nil)) } } label: {
                        Image(systemName: "xmark").font(Theme.plain(10)).foregroundStyle(Theme.faint)
                    }
                    .buttonStyle(.pointer)
                    .help("Remove the link")
                    Image(systemName: "arrow.up.right").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                }
            } else {
                TextField("Paste a link", text: $linkText)
                    .textFieldStyle(.plain)
                    .font(Theme.plain(13))
                    .onSubmit(saveLink)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.ink.opacity(0.05)))
                if let refusal = AddLinkPopover.refusal(for: linkText) {
                    Text(refusal).font(Theme.plain(11)).foregroundStyle(Theme.notice)
                }
            }
        }
    }

    private var ownerBinding: Binding<Owner> {
        Binding(
            get: { step.owner },
            set: { owner in
                if owner != step.owner { Task { await model.edit(card.id, .setStepOwner(title: step.title, owner)) } }
            }
        )
    }

    private func saveNote() {
        Task { await writeNote() }
    }

    private func writeNote() async {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let new: String? = trimmed.isEmpty ? nil : trimmed
        // Compare with the card as it is now: the popover may have saved already, or the step may be gone.
        guard let current = model.card(card.id)?.steps.first(where: { $0.title == step.title && $0.done == step.done }),
              new != current.note else { return }
        await model.edit(card.id, .setStepNote(title: step.title, new))
    }

    private func saveLink() {
        guard let url = AddLinkPopover.url(from: linkText) else { return }
        Task {
            if await model.edit(card.id, .setStepLink(title: step.title, url)) { linkText = "" }
        }
    }

    private func done() {
        model.panel = nil
        Task {
            await writeNote()
            await model.toggleStep(card.id, title: step.title)
        }
    }

    private func moveToNow() {
        model.panel = nil
        Task {
            await writeNote()
            await model.edit(card.id, .moveStep(title: step.title, toOpenIndex: 0))
        }
    }

    private func delete() {
        model.panel = nil
        Task { await model.edit(card.id, .dropStep(title: step.title)) }
    }
}
