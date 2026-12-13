import OrbitCore
import SwiftUI

/// The first app in the order as an app page header, the rest as ring cards in the same order.
struct OverviewView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let ordered = model.orderedCards
        let focus = ordered.first
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                VStack(alignment: .leading, spacing: 30) {
                    if let focus {
                        FocusHeader(card: focus, updated: model.store.isUpdated(focus.id), outdated: model.isOutdated(focus), cost: model.cost(focus), flags: model.headsUp(focus))
                            .keepOnTopMenu(focus.id)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18), count: 3), spacing: 18) {
                        ForEach(Array(ordered.dropFirst().enumerated()), id: \.element.id) { index, card in
                            Button {
                                model.route = .app(card.id)
                            } label: {
                                RingCard(card: card, updated: model.store.isUpdated(card.id), outdated: model.isOutdated(card), cost: model.cost(card), flags: model.headsUp(card))
                            }
                            .buttonStyle(.pointer)
                            .opacity(card.status == .resting ? 0.55 : 1)
                            .staggerIn(index + 2, step: 0.06, rise: 14)
                            .keepOnTopMenu(card.id)
                        }
                    }
                }
            }
            .padding(.horizontal, 48)
            .padding(.top, 64)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        // The approved layout measures from the window top; the toolbar floats over it.
        .ignoresSafeArea(.container, edges: .top)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Projects").font(Theme.rounded(28, .semibold))
                    Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .font(Theme.plain(14))
                        .foregroundStyle(Theme.faint)
                }
                // Apple's on-device model writes it; marked so it never reads as Serhii's own text.
                if let brief = TodayBrief.shared.brief(model.orderedCards) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "sparkles").font(Theme.plain(11)).foregroundStyle(Theme.sub)
                        Text(brief).font(Theme.plain(14)).foregroundStyle(Theme.state).lineLimit(1)
                    }
                    .help(brief + "\nBrief by Apple Intelligence on this Mac")
                    .transition(.opacity)
                }
            }
            Spacer()
            SearchField()
        }
    }
}

/// "Find an app or link  ⌘K"; opens search.
struct SearchField: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            model.paletteShown = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.sub)
                Text("Find an app or link").foregroundStyle(Theme.faint)
                Spacer()
                Text("⌘K")
                    .font(Theme.rounded(11, .bold))
                    .foregroundStyle(Theme.sub)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Theme.ink.opacity(0.08)))
            }
            .font(Theme.plain(13))
            .padding(.horizontal, 14)
            .frame(width: 320, height: 36)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.ink.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hair))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pointer)
    }
}
