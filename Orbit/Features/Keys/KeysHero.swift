import OrbitCore
import SwiftUI

/// The band on top of the Keys page: a ring of keys in place, what needs you, and a pill per
/// destination (Supabase secrets, Vault, each repo file) with its own small ring.
struct KeysHero: View {
    let rows: [KeyRow]

    var body: some View {
        let pushed = rows.filter { $0.status == .pushed }.count
        let missing = rows.filter { $0.status == .missing }.count
        let ready = rows.count - pushed - missing
        let warnings = KeyWarnings(rows)
        let tint = missing > 0 ? Theme.alert
            : (ready > 0 || warnings.worst != nil ? Theme.amber : KeyWords.green)
        HStack(alignment: .center, spacing: 20) {
            ring(pushed: pushed)
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(headline(missing: missing, ready: ready, warnings: warnings)).font(Theme.rounded(24, .bold))
                    HStack(spacing: 12) {
                        word("\(pushed) in place", KeyWords.green)
                        if ready > 0 { word("\(ready) ready to push", Theme.amber) }
                        if missing > 0 { word("\(missing) to add", Theme.alert) }
                        if let worst = warnings.worst { word(warnings.short, KeyWarningWords.color(worst)).help(warnings.help) }
                    }
                }
                HStack(spacing: 8) {
                    ForEach(KeyDestination.all(rows), id: \.title) { DestinationPill(place: $0) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background {
            Theme.tileFill
                .overlay(alignment: .topLeading) { Glow(color: tint, radius: 300).offset(x: -220, y: -230) }
                .overlay(alignment: .bottomTrailing) {
                    Glow(color: KeyWords.green, radius: 220)
                        .opacity(Double(pushed) / Double(max(rows.count, 1)) * 0.6)
                        .offset(x: 150, y: 170)
                }
                .clipShape(RoundedRectangle(cornerRadius: 22))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 22).strokeBorder(
                LinearGradient(colors: [tint.opacity(0.45), Theme.tileStroke], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
        )
    }

    private func headline(missing: Int, ready: Int, warnings: KeyWarnings) -> String {
        if missing == 1 { return "1 key needs you" }
        if missing > 1 { return "\(missing) keys need you" }
        if warnings.expired > 0 { return warnings.sentence }
        if ready > 0 { return "Ready to push" }
        return warnings.worst == nil ? "All keys in place" : warnings.sentence
    }

    private func ring(pushed: Int) -> some View {
        ZStack {
            ProgressRing(done: pushed, total: rows.count, accent: KeyWords.green, size: 84, lineWidth: 8, showsLabel: false)
            VStack(spacing: -2) {
                Text("\(pushed)").font(Theme.rounded(28, .bold))
                Text("of \(rows.count)").font(Theme.plain(10, .medium)).foregroundStyle(Theme.sub)
            }
        }
        // The ring's stroke reaches half its width past the frame; the scroll view would cut it.
        .padding(4)
    }

    private func word(_ text: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(Theme.plain(12, .medium)).foregroundStyle(Theme.sub)
        }
    }
}

/// One place keys are pushed to, with how many of its keys match.
struct KeyDestination {
    let title: String
    let symbol: String
    var done: Int
    var total: Int

    static func all(_ rows: [KeyRow]) -> [KeyDestination] {
        var order: [String] = []
        var found: [String: KeyDestination] = [:]
        for row in rows {
            for item in row.targets {
                let title: String = switch item.target {
                case .supabaseSecret: "Supabase secrets"
                case .supabaseVault: "Vault"
                case .envFile(let path, _), .xcconfig(let path, _): (path as NSString).lastPathComponent
                }
                if found[title] == nil {
                    order.append(title)
                    found[title] = KeyDestination(title: title, symbol: KeyWords.symbol(item.target), done: 0, total: 0)
                }
                found[title]?.total += 1
                if item.state == .matches { found[title]?.done += 1 }
            }
        }
        return order.compactMap { found[$0] }
    }
}

/// "◔ Vault 1/2": a small ring, the destination's name and its count.
private struct DestinationPill: View {
    let place: KeyDestination

    var body: some View {
        let full = place.done == place.total
        HStack(spacing: 8) {
            ZStack {
                ProgressRing(done: place.done, total: place.total, accent: KeyWords.green, size: 22, lineWidth: 3, showsLabel: false)
                Image(systemName: full ? "checkmark" : place.symbol).font(Theme.plain(8, .bold))
                    .foregroundStyle(full ? KeyWords.green : Theme.sub)
            }
            .padding(1)
            Text(place.title).font(Theme.plain(12, .semibold)).lineLimit(1)
            Text("\(place.done)/\(place.total)").font(Theme.plain(11, .medium))
                .foregroundStyle(full ? KeyWords.green : Theme.faint)
        }
        .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 5)
        .background(Capsule().fill(Theme.ink.opacity(0.06)))
        .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.08)))
    }
}
