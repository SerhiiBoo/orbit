import AppKit
import OrbitCore
import SwiftUI
import UniformTypeIdentifiers

/// One key: status dot, name, where it goes, where to get it, and its actions. A missing manual
/// key shows its own add field (paste, or drop a file); values never show once stored.
struct KeyRowView: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let row: KeyRow
    var compact = false
    @State private var draft = ""
    @State private var adding = false
    @State private var dropping = false
    @State private var confirmRotate = false

    private var spec: KeySpec { row.spec }
    private var busy: Bool { model.keys.keys(card.id)?.busy != nil }
    private var failure: String? { model.keys.keys(card.id)?.outcome?.failures[spec.name] }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            KeyStatusDot(status: row.status)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 5) {
                title
                targets
                if let failure {
                    Text(failure).font(Theme.plain(11)).foregroundStyle(Theme.alert).lineLimit(2)
                } else if row.status == .missing || adding, let how = spec.how, !compact {
                    Text(how).font(Theme.plain(11)).foregroundStyle(Theme.sub).lineLimit(2)
                }
                if (row.status == .missing || adding) && spec.kind == .manual {
                    addField
                }
            }
            Spacer(minLength: 8)
            actions
        }
        .padding(.vertical, compact ? 8 : 11)
        .padding(.horizontal, 14)
        .contentShape(Rectangle())
        .confirmationDialog("Make a new \(spec.name)?", isPresented: $confirmRotate) {
            Button("Make new value") { Task { await model.keys.generate(spec, card: card) } }
        } message: {
            Text("The old value stops working once the new one is pushed.")
        }
    }

    private var title: some View {
        HStack(spacing: 8) {
            Text(spec.name).font(.system(size: 13, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                .lineLimit(1).textSelection(.enabled)
            KeyTag(text: kindWord)
            if let shared = spec.shared { KeyTag(text: "shared · \(shared)") }
            if let source = spec.source, row.status == .missing || adding {
                Link(destination: source) {
                    HStack(spacing: 3) {
                        Text("Get it")
                        Image(systemName: "arrow.up.right").font(Theme.plain(9, .bold))
                    }
                    .font(Theme.plain(11, .medium))
                }
                .pointerStyle(.link)
            }
        }
    }

    private var kindWord: String {
        switch spec.kind {
        case .manual: spec.isFile ? "file" : "manual"
        case .generated: "generated"
        case .fixed: "fixed"
        }
    }

    /// "Supabase secret ✓ · Vault · territory_push_secret ↻ · supabase/functions/.env –".
    private var targets: some View {
        HStack(spacing: 10) {
            ForEach(Array(row.targets.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 4) {
                    Image(systemName: KeyWords.symbol(item.state)).font(Theme.plain(9, .bold))
                        .foregroundStyle(KeyWords.color(item.state, hasValue: row.fingerprint != nil))
                    Text(item.target.label).font(Theme.plain(11)).foregroundStyle(Theme.sub).lineLimit(1)
                }
                .help(KeyWords.help(item.state))
            }
        }
    }

    private var addField: some View {
        HStack(spacing: 8) {
            if spec.isFile {
                dropZone
            } else {
                SecureField("Paste \(spec.name)", text: $draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.ink.opacity(0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.ink.opacity(0.1)))
                    .onSubmit(save)
                Button("Save", action: save)
                    .buttonStyle(.pointer)
                    .font(Theme.plain(12, .semibold))
                    .disabled(draft.isEmpty || busy)
            }
            if adding {
                Button("Cancel") { adding = false; draft = "" }
                    .buttonStyle(.pointer).font(Theme.plain(12)).foregroundStyle(Theme.sub)
            }
        }
        .frame(maxWidth: 420, alignment: .leading)
    }

    private var dropZone: some View {
        Button(action: chooseFile) {
            HStack(spacing: 8) {
                Image(systemName: "doc.badge.plus").font(Theme.plain(12))
                Text(dropping ? "Drop to save" : "Drop the file here or choose it").font(Theme.plain(12, .medium))
            }
            .foregroundStyle(dropping ? Theme.text : Theme.sub)
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.ink.opacity(dropping ? 0.08 : 0.03)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.ink.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pointer)
        .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in saveFile(url) }
            }
            return true
        }
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 6) {
            switch (spec.kind, row.status) {
            case (.generated, .missing):
                KeyButton(title: "Generate", prominent: true) { Task { await model.keys.generate(spec, card: card) } }
            case (.manual, .missing):
                EmptyView()
            default:
                if row.status == .set || row.status == .outdated {
                    KeyButton(title: "Push", prominent: true) { model.keys.requestPush(card, names: [spec.name]) }
                }
                if spec.kind == .generated {
                    KeyButton(title: "Rotate") { confirmRotate = true }
                } else if spec.kind == .manual, !adding {
                    KeyButton(title: "Replace") { adding = true }
                }
            }
        }
        .disabled(busy)
    }

    private func save() {
        let value = draft
        draft = ""
        adding = false
        guard !value.isEmpty else { return }
        Task { await model.keys.store(value, for: spec, card: card) }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose the file for \(spec.name)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        saveFile(url)
    }

    private func saveFile(_ url: URL) {
        adding = false
        Task { await model.keys.storeFile(url, for: spec, card: card) }
    }
}

struct KeyStatusDot: View {
    let status: KeyStatus

    var body: some View {
        Circle().fill(KeyWords.color(status)).frame(width: 9, height: 9)
            .shadow(color: KeyWords.color(status).opacity(status == .missing ? 0.6 : 0), radius: 4)
            .help(KeyWords.word(status))
    }
}

struct KeyTag: View {
    let text: String

    var body: some View {
        Text(text).font(Theme.plain(10, .medium)).foregroundStyle(Theme.faint)
            .padding(.horizontal, 6).padding(.vertical, 1.5)
            .background(Capsule().fill(Theme.ink.opacity(0.05)))
    }
}

struct KeyButton: View {
    let title: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(Theme.plain(12, .semibold))
                .foregroundStyle(prominent ? Theme.inverse : Theme.text)
                .padding(.horizontal, 11).padding(.vertical, 5)
                .background(Capsule().fill(prominent ? Theme.ink.opacity(0.9) : Theme.ink.opacity(0.07)))
                .contentShape(Capsule())
        }
        .buttonStyle(.pointer)
    }
}

/// The words and colours of key states, one place for every Keys view.
enum KeyWords {
    static let green = Color.dynamic(dark: 0x5BD68A, light: 0x1E8C4A)

    static func color(_ status: KeyStatus) -> Color {
        switch status {
        case .missing: Theme.alert
        case .set: Theme.amber
        case .pushed: green
        case .outdated: Theme.amber
        }
    }

    static func word(_ status: KeyStatus) -> String {
        switch status {
        case .missing: "missing"
        case .set: "set, not pushed"
        case .pushed: "pushed"
        case .outdated: "out of date"
        }
    }

    static func symbol(_ state: TargetState) -> String {
        switch state {
        case .matches: "checkmark"
        case .differs: "arrow.triangle.2.circlepath"
        case .missing: "minus"
        case .present: "questionmark"
        case .unknown: "circle.dotted"
        }
    }

    static func color(_ state: TargetState, hasValue: Bool) -> Color {
        switch state {
        case .matches: green
        case .differs: Theme.amber
        case .missing: hasValue ? Theme.amber : Theme.faint
        case .present, .unknown: Theme.faint
        }
    }

    static func help(_ state: TargetState) -> String {
        switch state {
        case .matches: "Holds the current value"
        case .differs: "Holds an older value"
        case .missing: "Not there yet"
        case .present: "There, made outside Orbit; push to be sure"
        case .unknown: "Not checked yet"
        }
    }
}
