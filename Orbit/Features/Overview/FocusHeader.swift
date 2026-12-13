import OrbitCore
import SwiftUI

/// The first app on the Overview: ring, name and state, the path line and the Now card.
struct FocusHeader: View {
    @Environment(AppModel.self) private var model
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month
    let card: Card
    let updated: Bool
    let outdated: Bool
    let cost: AppCost
    let flags: [HeadsUpFlag]

    var body: some View {
        let accent = Color(cardAccent: card.accent)
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 22) {
                ProgressRing(done: card.doneSteps.count, total: card.steps.count, accent: accent)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(card.name).font(Theme.rounded(40, .bold)).lineLimit(1)
                        ChangeWords(updated: updated, outdated: outdated, accent: accent)
                    }
                    Text(card.state).font(Theme.plain(16)).foregroundStyle(Theme.state).lineLimit(2)
                }
                Spacer(minLength: 12)
                VStack(alignment: .trailing, spacing: 8) {
                    LinkIcons(links: card.pinnedLinks, size: 26)
                    HStack(spacing: 12) {
                        HeadsUpLine(flags: flags, size: 12)
                        Text(overviewCostText(cost, period)).font(Theme.plain(12)).foregroundStyle(Theme.faint)
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { model.route = .app(card.id) }
            .pointerStyle(.link)
            HStack(alignment: .center, spacing: 36) {
                PathLine(card: card, accent: accent)
                    .frame(height: 130)
                    .padding(.horizontal, 50)
                Group {
                    if card.openSteps.isEmpty {
                        AllDoneCard(card: card, accent: accent, compact: true)
                    } else {
                        FocusNow(step: card.openSteps.first, accent: accent)
                    }
                }
                    .frame(width: 250, height: 130)
                    .staggerIn(4, step: 0.08, rise: 12)
            }
        }
    }
}

/// The Now card of the first app: accent gradient, NOW label, owner and title.
struct FocusNow: View {
    let step: Step?
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("NOW").font(Theme.plain(9, .bold)).tracking(Theme.sectionTracking).foregroundStyle(accent)
                Spacer(minLength: 0)
                if let step { OwnerGlyph(owner: step.owner, size: 10) }
            }
            if let step {
                Text(step.title).font(Theme.rounded(19, .semibold)).lineLimit(3)
            } else {
                Text("No open steps").font(Theme.plain(12)).foregroundStyle(Theme.faint)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14).fill(
            LinearGradient(colors: [accent.opacity(0.3), accent.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)
        ))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.45)))
        .hoverLift(accent: accent, cornerRadius: 14, scale: 1.03)
    }
}

/// The "updated" / "outdated" words after an app name.
struct ChangeWords: View {
    let updated: Bool
    let outdated: Bool
    let accent: Color

    var body: some View {
        if updated {
            Text("updated").font(Theme.plain(11, .semibold)).foregroundStyle(accent)
        }
        if outdated {
            Text("outdated").font(Theme.plain(11, .medium)).foregroundStyle(Theme.faint)
        }
    }
}

func overviewCostText(_ cost: AppCost, _ period: CostPeriod) -> String {
    cost.perMonth > 0 ? Money.text(cost.perMonth, period) + " " + period.suffix : "no cost yet"
}
