import OrbitCore
import SwiftUI

/// An app's keys as one card per place you get them (Apple Developer, Resend, Supabase,
/// Made by Orbit, Fixed in secrets.yml), under the hero band.
struct KeysBySource: View {
    let card: Card
    let rows: [KeyRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            KeysHero(rows: rows)
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 14, alignment: .top), GridItem(.flexible(), spacing: 14, alignment: .top)],
                spacing: 14
            ) {
                ForEach(groups, id: \.source.title) { group in
                    KeySourceCard(card: card, source: group.source, rows: group.rows)
                }
            }
        }
    }

    /// Cards with keys to add first, then in the order the keys appear in secrets.yml.
    var groups: [(source: KeySource, rows: [KeyRow])] {
        var titles: [String] = []
        var found: [String: (KeySource, [KeyRow])] = [:]
        // Inside a card: missing first, then what still needs a push, then done; a date to look at goes first in each.
        let rank: [KeyStatus: Int] = [.missing: 0, .outdated: 1, .set: 2, .pushed: 3]
        let warned = Set(KeyWarnings(rows).items.map(\.row.id))
        func order(_ item: (offset: Int, element: KeyRow)) -> (Int, Int, Int) {
            (rank[item.element.status] ?? 0, warned.contains(item.element.id) ? 0 : 1, item.offset)
        }
        let sorted = rows.enumerated().sorted { order($0) < order($1) }.map(\.element)
        for row in sorted {
            let source = KeySource(row.spec)
            if found[source.title] == nil {
                titles.append(source.title)
                found[source.title] = (source, [])
            }
            found[source.title]?.1.append(row)
        }
        let groups = titles.compactMap { found[$0] }.map { (source: $0.0, rows: $0.1) }
        return groups.filter { $0.rows.contains { $0.status == .missing } } + groups.filter { !$0.rows.contains { $0.status == .missing } }
    }
}

/// A source's keys under a header tinted in the source's colour, with a status pill and Open.
struct KeySourceCard: View {
    let card: Card
    let source: KeySource
    let rows: [KeyRow]

    var body: some View {
        let lacking = rows.filter { $0.status == .missing }.count
        VStack(alignment: .leading, spacing: 0) {
            header(lacking: lacking)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 {
                        Rectangle().fill(Theme.ink.opacity(0.06)).frame(height: 1).padding(.leading, 17)
                    }
                    KeySourceLine(card: card, row: row).padding(.vertical, 9)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Theme.tileFill)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(lacking > 0 ? Theme.alert.opacity(0.35) : Theme.tileStroke))
    }

    private func header(lacking: Int) -> some View {
        let done = rows.allSatisfy { $0.status == .pushed }
        let warnings = KeyWarnings(rows)
        // An expired key comes before a push; one that expires soon comes after it.
        let warned = lacking == 0 && warnings.worst != nil && (done || warnings.expired > 0)
        let tint = lacking > 0 ? Theme.alert
            : (warned ? warnings.worst.map(KeyWarningWords.color) ?? Theme.amber : (done ? KeyWords.green : Theme.amber))
        let symbol = warned ? warnings.worst.map(KeyWarningWords.symbol) ?? "clock"
            : (done ? "checkmark" : (lacking > 0 ? "plus" : "arrow.up"))
        return HStack(spacing: 11) {
            source.icon(36)
            VStack(alignment: .leading, spacing: 1) {
                Text(source.title).font(Theme.rounded(15, .semibold))
                Text(rows.count == 1 ? "1 key" : "\(rows.count) keys").font(Theme.plain(11)).foregroundStyle(Theme.sub)
            }
            Spacer(minLength: 6)
            HStack(spacing: 4) {
                Image(systemName: symbol).font(Theme.plain(9, .bold))
                Text(lacking > 0 ? "\(lacking) to add" : (warned ? warnings.short : (done ? "all pushed" : "ready to push")))
            }
            .font(Theme.plain(11, .semibold)).foregroundStyle(tint)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(Capsule().fill(tint.opacity(0.14)))
            if let url = rows.compactMap(\.spec.source).first {
                Link(destination: url) {
                    HStack(spacing: 4) {
                        Text("Open")
                        Image(systemName: "arrow.up.right").font(Theme.plain(9, .bold))
                    }
                    .font(Theme.plain(12, .semibold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(Theme.tileFill.opacity(0.7)))
                    .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.14)))
                }
                .pointerStyle(.link)
                .help(url.absoluteString)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .background(source.color.opacity(0.16))
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.ink.opacity(0.07)).frame(height: 1) }
    }
}

/// One key on a card: status, name, its action, and a chip per destination under the name. A missing
/// key shows its how-to and paste field or file drop; the menu holds Replace, Make new value and Open.
struct KeySourceLine: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let row: KeyRow
    @State private var replacing = false
    @State private var confirmRotate = false

    private var spec: KeySpec { row.spec }
    private var warning: KeyWarning? { KeyWarnings([row]).worst }
    private var busy: Bool { model.keys.keys(card.id)?.busy != nil }
    private var failure: String? { model.keys.keys(card.id)?.outcome?.failures[spec.name] }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                KeyStatusDot(status: row.status, warning: warning)
                Text(spec.name).font(.system(size: 12, weight: .semibold, design: .monospaced)).lineLimit(1)
                    .help(spec.how ?? KeyWords.word(row.status))
                Spacer(minLength: 6)
                if let warning { KeyCountdown(row: row, warning: warning, compact: row.status != .pushed) }
                action
                menu
            }
            HStack(spacing: 6) {
                ForEach(Array(row.targets.enumerated()), id: \.offset) { _, item in
                    DestinationChip(target: item.target, state: item.state, hasValue: row.fingerprint != nil)
                }
            }
            .padding(.leading, 17)
            if let failure {
                Text(failure).font(Theme.plain(11)).foregroundStyle(Theme.alert).lineLimit(2).padding(.leading, 17)
            }
            if spec.kind == .manual, row.status == .missing || replacing {
                if let how = spec.how {
                    Text(how).font(Theme.plain(11)).foregroundStyle(Theme.sub)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 17)
                }
                KeyValueField(card: card, spec: spec, onDone: replacing ? { replacing = false } : nil)
                    .padding(.leading, 17)
            }
        }
        .confirmationDialog("Make a new \(spec.name)?", isPresented: $confirmRotate) {
            Button("Make new value") { Task { await model.keys.generate(spec, card: card) } }
        } message: {
            Text("The old value stops working once the new one is pushed.")
        }
    }

    @ViewBuilder
    private var action: some View {
        if spec.kind == .generated, row.status == .missing {
            QuietButton(title: "Generate") { Task { await model.keys.generate(spec, card: card) } }.disabled(busy)
        } else if row.status == .set || row.status == .outdated {
            QuietButton(title: "Push") { model.keys.requestPush(card, names: [spec.name]) }.disabled(busy)
        }
    }

    @ViewBuilder
    private var menu: some View {
        if spec.kind != .fixed, row.status != .missing {
            Menu {
                if spec.kind == .manual { Button("Replace Value…") { replacing = true } }
                if spec.kind == .generated { Button("Make New Value…") { confirmRotate = true } }
                if let source = spec.source { Link("Open \(KeySource(spec).title)", destination: source) }
            } label: {
                Image(systemName: "ellipsis").font(Theme.plain(11, .semibold)).foregroundStyle(Theme.sub)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(busy)
        }
    }
}

/// Where a key's value comes from: a website (Apple Developer, Resend, Supabase), Orbit, or the manifest.
@MainActor
struct KeySource {
    let title: String
    let monogram: String?
    let symbol: String?

    init(_ spec: KeySpec) {
        switch spec.kind {
        case .generated:
            title = "Made by Orbit"
            monogram = nil
            symbol = "sparkles"
        case .fixed:
            title = "Fixed in secrets.yml"
            monogram = nil
            symbol = "pin.fill"
        case .manual:
            let host = spec.source?.host() ?? ""
            title = host.contains("apple.com") ? "Apple Developer"
                : host.contains("resend") ? "Resend"
                : host.contains("supabase") ? "Supabase"
                : host.isEmpty ? "By hand" : host
            monogram = title + " " + host
            symbol = nil
        }
    }

    var color: Color {
        if let monogram { return Monogram.style(for: monogram).color }
        return symbol == "sparkles" ? Color(hex: 0xB07CFF) : Theme.sub
    }

    @ViewBuilder
    func icon(_ size: CGFloat) -> some View {
        if let monogram {
            Monogram(name: monogram, size: size)
        } else {
            Image(systemName: symbol ?? "key").font(.system(size: size * 0.45, weight: .bold))
                .foregroundStyle(color)
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: size * 0.28).fill(color.opacity(0.18)))
        }
    }
}

/// "▤ Supabase secret ✓" as a small capsule tinted by what the target holds.
struct DestinationChip: View {
    let target: KeyTarget
    let state: TargetState
    let hasValue: Bool

    var body: some View {
        let color = KeyWords.color(state, hasValue: hasValue)
        HStack(spacing: 5) {
            Image(systemName: KeyWords.symbol(target)).font(Theme.plain(9))
            Text(target.label).lineLimit(1)
            if state == .matches { Image(systemName: "checkmark").font(Theme.plain(8, .bold)) }
        }
        .font(Theme.plain(10.5, .medium))
        .foregroundStyle(state == .matches ? color : Theme.sub)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(state == .matches ? 0.12 : 0.06)))
        .help(target.label + ": " + KeyWords.help(state))
    }
}
