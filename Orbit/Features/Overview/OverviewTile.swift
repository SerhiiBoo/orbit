import OrbitCore
import SwiftUI

/// One app on the overview: name and "updated"/"outdated", state, the Now step, pinned links, cost.
struct OverviewTile: View {
    let card: Card
    let updated: Bool
    let outdated: Bool
    let cost: AppCost

    var body: some View {
        let accent = Color(cardAccent: card.accent)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                nameLine(accent)
                Spacer()
                if card.status == .resting {
                    Text("resting").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                }
            }
            Text(card.state)
                .font(Theme.plain(15)).foregroundStyle(Theme.sub)
                .lineLimit(2)
                .frame(height: 40, alignment: .topLeading)
            Rectangle().fill(Theme.tileStroke).frame(height: 1)
            if let now = card.openSteps.first {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text("Next").font(Theme.plain(12)).foregroundStyle(Theme.faint)
                        OwnerTag(owner: now.owner)
                    }
                    Text(now.title)
                        .font(Theme.plain(15, .medium))
                        .lineLimit(2)
                        .frame(height: 40, alignment: .topLeading)
                }
            }
            Spacer(minLength: 0)
            HStack {
                LinkIcons(links: card.pinnedLinks, size: 24)
                Spacer()
                Text(costText).font(Theme.plain(12)).foregroundStyle(Theme.faint)
            }
        }
        .padding(22)
        .frame(height: 300)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.tileFill))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(updated ? accent.opacity(0.5) : Theme.tileStroke))
        .contentShape(RoundedRectangle(cornerRadius: 22))
    }

    private func nameLine(_ accent: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(accent).frame(width: 9.6, height: 9.6)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
            Text(card.name).font(Theme.rounded(24, .semibold)).lineLimit(1)
            if updated {
                Text("updated").font(Theme.plain(11, .semibold)).foregroundStyle(accent)
            }
            if outdated {
                Text("outdated").font(Theme.plain(11, .medium)).foregroundStyle(Theme.faint)
            }
        }
    }

    private var costText: String {
        cost.perMonth > 0 ? Money.text(cost.perMonth) + " / mo" : "no cost yet"
    }
}
