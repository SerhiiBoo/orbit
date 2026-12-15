import OrbitCore
import SwiftUI

/// An app's keys as one glowing card per place you get them (Apple Developer, Resend, Supabase,
/// Made by Orbit, Fixed in secrets.yml), under a ring of how many are in place. Picked as 4f.
struct KeysBySource: View {
    let card: Card
    let rows: [KeyRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            KeysHero(rows: rows)
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 12, alignment: .top), GridItem(.flexible(), spacing: 12, alignment: .top)],
                spacing: 12
            ) {
                ForEach(groups, id: \.source.title) { group in
                    KeySourceCard(card: card, source: group.source, rows: group.rows)
                }
            }
        }
    }

    /// Cards with keys to add first, then in the order the keys appear in secrets.yml.
    private var groups: [(source: KeySource, rows: [KeyRow])] {
        var order: [String] = []
        var found: [String: (KeySource, [KeyRow])] = [:]
        // Inside a card: missing first, then what still needs a push, then done.
        let rank: [KeyStatus: Int] = [.missing: 0, .outdated: 1, .set: 2, .pushed: 3]
        let sorted = rows.enumerated().sorted { lhs, rhs in
            (rank[lhs.element.status] ?? 0, lhs.offset) < (rank[rhs.element.status] ?? 0, rhs.offset)
        }.map(\.element)
        for row in sorted {
            let source = KeySource(row.spec)
            if found[source.title] == nil {
                order.append(source.title)
                found[source.title] = (source, [])
            }
            found[source.title]?.1.append(row)
        }
        let groups = order.compactMap { found[$0] }.map { (source: $0.0, rows: $0.1) }
        return groups.filter { $0.rows.contains { $0.status == .missing } } + groups.filter { !$0.rows.contains { $0.status == .missing } }
    }
}

/// "5 of 8 keys in place" beside a ring.
struct KeysHero: View {
    let rows: [KeyRow]

    var body: some View {
        let pushed = rows.filter { $0.status == .pushed }.count
        let missing = rows.filter { $0.status == .missing }.count
        let ready = rows.count - pushed - missing
        HStack(spacing: 18) {
            ZStack {
                ProgressRing(done: pushed, total: rows.count, accent: KeyWords.green, size: 64, lineWidth: 6, showsLabel: false)
                Image(systemName: "key.fill").font(Theme.plain(18, .semibold)).foregroundStyle(Theme.strong)
            }
            // The ring's stroke reaches half its width past the frame; the scroll view would cut it.
            .padding(4)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(pushed) of \(rows.count) keys in place").font(Theme.rounded(22, .bold))
                HStack(spacing: 12) {
                    if missing > 0 { word("\(missing) need you", Theme.alert) }
                    if ready > 0 { word("\(ready) ready to push", Theme.amber) }
                    if missing == 0, ready == 0 { word("all pushed", KeyWords.green) }
                }
            }
        }
    }

    private func word(_ text: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(Theme.plain(12, .medium)).foregroundStyle(Theme.sub)
        }
    }
}

private struct KeySourceCard: View {
    let card: Card
    let source: KeySource
    let rows: [KeyRow]

    var body: some View {
        let lacking = rows.filter { $0.status == .missing }.count
        let done = rows.allSatisfy { $0.status == .pushed }
        let tint = lacking > 0 ? Theme.alert : (done ? KeyWords.green : Theme.amber)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                source.icon(34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(source.title).font(Theme.rounded(15, .semibold))
                    Text(lacking > 0 ? "\(lacking) to add" : (done ? "all pushed" : "ready to push"))
                        .font(Theme.plain(11, .medium)).foregroundStyle(tint)
                }
                Spacer(minLength: 6)
                if let url = rows.compactMap(\.spec.source).first {
                    Link(destination: url) {
                        HStack(spacing: 4) {
                            Text("Open")
                            Image(systemName: "arrow.up.right").font(Theme.plain(9, .bold))
                        }
                        .font(Theme.plain(12, .semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.18)))
                    }
                    .pointerStyle(.link)
                    .help(url.absoluteString)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(rows) { row in KeySourceLine(card: card, row: row) }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background {
            Theme.tileFill
                .overlay(alignment: .topLeading) { Glow(color: source.color, radius: 170).offset(x: -130, y: -140) }
                .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(lacking > 0 ? Theme.alert.opacity(0.35) : Theme.tileStroke))
    }
}

/// One key on a card: status, name, an icon per destination, and its action. A missing key shows
/// its paste field or file drop under the name; the menu holds Replace, Make new value and the how-to.
private struct KeySourceLine: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let row: KeyRow
    @State private var replacing = false
    @State private var confirmRotate = false

    private var spec: KeySpec { row.spec }
    private var busy: Bool { model.keys.keys(card.id)?.busy != nil }
    private var failure: String? { model.keys.keys(card.id)?.outcome?.failures[spec.name] }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                KeyStatusDot(status: row.status)
                Text(spec.name).font(.system(size: 12, weight: .semibold, design: .monospaced)).lineLimit(1)
                    .help(spec.how ?? KeyWords.word(row.status))
                Spacer(minLength: 6)
                ForEach(Array(row.targets.enumerated()), id: \.offset) { _, item in
                    Image(systemName: KeyWords.symbol(item.target)).font(Theme.plain(10))
                        .foregroundStyle(KeyWords.color(item.state, hasValue: row.fingerprint != nil))
                        .help(item.target.label + ": " + KeyWords.help(item.state))
                }
                action
                menu
            }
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
