import OrbitCore
import SwiftUI

/// An app's keys: summary and buttons on top, then one row per key, missing first. Used by the
/// Keys sheet and the Keys page.
struct KeysList: View {
    @Environment(AppModel.self) private var model
    let card: Card
    var showsTitle = true
    var compact = false

    private var keys: KeysCenter.AppKeys? { model.keys.keys(card.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let pending = model.keys.pendingApproval, pending.cardID == card.id {
                KeysApproval(card: card)
            }
            if let error = keys?.error {
                Text(error).font(Theme.plain(12)).foregroundStyle(Theme.alert)
            } else if keys?.manifest == nil {
                empty
            } else {
                rows
            }
        }
        .task(id: card.id) { await model.keys.load(card) }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if showsTitle {
                Text("Keys").font(Theme.rounded(20, .semibold))
            }
            summary
            Spacer()
            if let outcome = keys?.outcome {
                Text(outcome.text).font(Theme.plain(12, .medium))
                    .foregroundStyle(outcome.ok ? KeyWords.green : Theme.alert)
                    .lineLimit(1)
            }
            if let busy = keys?.busy {
                ProgressView().controlSize(.small)
                Text(busy == .pushing ? "Pushing…" : "Checking…").font(Theme.plain(12)).foregroundStyle(Theme.sub)
            } else if keys?.manifest != nil {
                KeyButton(title: "Check") { Task { await model.keys.check(card) } }
                    .help(checkedHelp)
                if (keys?.toPush ?? 0) > 0 {
                    KeyButton(title: "Push all", prominent: true) { model.keys.requestPush(card) }
                }
            }
        }
    }

    private var summary: some View {
        HStack(spacing: 10) {
            if let keys, keys.manifest != nil {
                if keys.missing > 0 { count(keys.missing, "missing", Theme.alert) }
                if keys.toPush > 0 { count(keys.toPush, "to push", Theme.amber) }
                if keys.pushed > 0 { count(keys.pushed, "pushed", KeyWords.green) }
            }
        }
    }

    private func count(_ number: Int, _ word: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text("\(number) \(word)").font(Theme.plain(12, .medium)).foregroundStyle(Theme.sub)
        }
    }

    private var checkedHelp: String {
        guard let checked = keys?.checked else { return "Ask Supabase and the repo files what they hold" }
        return "Last checked \(checked.formatted(date: .abbreviated, time: .shortened))"
    }

    private var rows: some View {
        let sorted = (keys?.rows ?? []).sorted { KeysList.order($0.status) < KeysList.order($1.status) }
        return VStack(spacing: 0) {
            ForEach(Array(sorted.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Rectangle().fill(Theme.hair).frame(height: 1).padding(.leading, 35) }
                KeyRowView(card: card, row: row, compact: compact)
            }
        }
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.tileFill))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.tileStroke))
    }

    /// Missing first, then what still needs a push, then done.
    static func order(_ status: KeyStatus) -> Int {
        switch status {
        case .missing: 0
        case .outdated: 1
        case .set: 2
        case .pushed: 3
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("No secrets.yml in this app's repo yet.").font(Theme.plain(13, .medium)).foregroundStyle(Theme.sub)
            Text("Agents list the keys the app needs there; values never go in the file.")
                .font(Theme.plain(12)).foregroundStyle(Theme.faint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.ink.opacity(0.03)))
    }
}

/// Before the first push, and whenever `secrets.yml` sends a key somewhere new: every key and
/// target, to approve once.
struct KeysApproval: View {
    @Environment(AppModel.self) private var model
    let card: Card

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Approve where these keys go").font(Theme.plain(13, .semibold))
            Text("secrets.yml is new or changed. Pushes go only to these places:")
                .font(Theme.plain(12)).foregroundStyle(Theme.sub)
            if let manifest = model.keys.keys(card.id)?.manifest {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(KeyApproval.plan(manifest), id: \.self) { line in
                        Text(line).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.strong)
                    }
                }
                Text("in \(card.repo ?? "")").font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
            HStack {
                Spacer()
                KeyButton(title: "Cancel") { model.keys.pendingApproval = nil }
                KeyButton(title: "Approve and push", prominent: true) { model.keys.approveAndPush(card) }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.amber.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.amber.opacity(0.3)))
    }
}
