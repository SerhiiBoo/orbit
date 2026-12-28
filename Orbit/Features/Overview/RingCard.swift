import OrbitCore
import SwiftUI

/// One app on the Overview after the first: ring, name, state, Now step, links and cost.
struct RingCard: View {
    let card: Card
    let updated: Bool
    let outdated: Bool
    let cost: AppCost
    let flags: [HeadsUpFlag]
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    private let radius: CGFloat = 20
    private let glow: CGFloat = 120

    var body: some View {
        let accent = Color(cardAccent: card.accent)
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                ProgressRing(done: card.doneSteps.count, total: card.steps.count, accent: accent, size: 44, lineWidth: 3, showsLabel: false)
                AppIconView(card: card, size: 34)
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(card.name).font(Theme.rounded(19, .bold)).lineLimit(1)
                    ChangeWords(updated: updated, outdated: outdated, accent: accent)
                    Spacer(minLength: 0)
                    if card.status == .resting {
                        Text("resting").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                    }
                }
                Text(card.state).font(Theme.plain(12)).foregroundStyle(Theme.sub).lineLimit(1)
                // Always one line here, so every card in the grid has the same height.
                Group {
                    if let now = card.openSteps.first {
                        HStack(spacing: 5) {
                            Image(systemName: OwnerGlyph.symbol(now.owner)).foregroundStyle(accent)
                            Text(now.title).lineLimit(1)
                        }
                    } else {
                        Text("No open steps").foregroundStyle(Theme.faint)
                    }
                }
                .font(Theme.plain(13, .medium))
                .padding(.top, 2)
                HStack {
                    LinkIcons(links: card.pinnedLinks, size: 18)
                        .frame(height: 18)
                    Spacer(minLength: 8)
                    // Flags win over the cost when the row is short of room.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) {
                            HeadsUpLine(flags: flags, short: true)
                            Text(overviewCostText(cost, period)).font(Theme.plain(11)).foregroundStyle(Theme.faint)
                        }
                        HeadsUpLine(flags: flags, short: true)
                        HeadsUpLine(flags: Array(flags.prefix(2)), short: true)
                        HeadsUpLine(flags: Array(flags.prefix(1)), short: true)
                    }
                }
                .padding(.top, 6)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // An overlay keeps the card's size; the glow is much bigger than the card.
            Theme.tileFill
                .overlay(alignment: .topLeading) {
                    Glow(color: accent, radius: glow).offset(x: -glow, y: -glow)
                }
                .clipShape(RoundedRectangle(cornerRadius: radius))
        }
        .overlay(RoundedRectangle(cornerRadius: radius).stroke(updated ? accent.opacity(0.5) : Theme.tileStroke))
        .contentShape(RoundedRectangle(cornerRadius: radius))
        .hoverLift(accent: accent, cornerRadius: radius, scale: 1.008)
    }
}
