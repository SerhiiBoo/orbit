import AppKit
import OrbitCore
import SwiftUI
import UniformTypeIdentifiers

/// Where a key's value goes in: a paste field, or a drop zone for a file key (.p8). The value goes
/// straight to the Keychain and never shows again.
struct KeyValueField: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let spec: KeySpec
    /// Called after a save or Cancel, so a Replace field can close.
    var onDone: (() -> Void)?
    @State private var draft = ""
    @State private var dropping = false

    private var busy: Bool { model.keys.keys(card.id)?.busy != nil }

    var body: some View {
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
            if let onDone {
                Button("Cancel") { draft = ""; onDone() }
                    .buttonStyle(.pointer).font(Theme.plain(12)).foregroundStyle(Theme.sub)
            }
        }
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
        .disabled(busy)
        .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in saveFile(url) }
            }
            return true
        }
    }

    private func save() {
        let value = draft
        draft = ""
        guard !value.isEmpty else { return }
        onDone?()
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
        onDone?()
        Task { await model.keys.storeFile(url, for: spec, card: card) }
    }
}

struct KeyStatusDot: View {
    let status: KeyStatus
    var warning: KeyWarning?

    var body: some View {
        Circle().fill(warning.map(KeyWarningWords.color) ?? KeyWords.color(status)).frame(width: 9, height: 9)
            .shadow(color: KeyWords.color(status).opacity(status == .missing ? 0.6 : 0), radius: 4)
            .help(KeyWords.word(status))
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

/// A small outlined action, so a list of keys doesn't turn into a column of white buttons.
struct QuietButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(Theme.plain(12, .semibold)).foregroundStyle(Theme.text)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.18)))
                .contentShape(Capsule())
                .fixedSize()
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
        case .matches: "holds the current value"
        case .differs: "holds an older value"
        case .missing: "not there yet"
        case .present: "there, made outside Orbit; push to be sure"
        case .unknown: "not checked yet"
        }
    }

    /// The icon of a destination: Supabase secrets, Vault, a repo file.
    static func symbol(_ target: KeyTarget) -> String {
        switch target {
        case .supabaseSecret: "server.rack"
        case .supabaseVault: "lock.shield"
        case .envFile, .xcconfig: "doc.text"
        }
    }
}
