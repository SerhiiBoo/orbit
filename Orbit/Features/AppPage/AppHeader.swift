import OrbitCore
import SwiftUI

/// Ring, name and state; figures (on develop, on phones, per month); "Since you looked".
struct AppHeader: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let accent: Color
    let since: [LogLine]
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        HStack(alignment: .center, spacing: 22) {
            ProgressRing(done: card.doneSteps.count, total: card.steps.count, accent: accent)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 12) {
                    AppIconView(card: card, size: 44)
                    Text(card.name).font(Theme.rounded(40, .bold)).lineLimit(1)
                }
                Text(card.state).font(Theme.plain(16)).foregroundStyle(Theme.state).lineLimit(2)
            }
            Spacer(minLength: 12)
            HStack(spacing: 30) {
                developFigure
                installedFigure
                costFigure
                KeysFigure(card: card)
            }
            .fixedSize()
            sinceLooked
        }
    }

    private func figure(_ value: String, _ caption: String, valueColor: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(Theme.rounded(20, .semibold)).foregroundStyle(valueColor)
            Text(caption).font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
    }

    /// The version in `project.yml`; "3 to ship" when develop has commits the release branch lacks.
    private var developFigure: some View {
        let repo = model.repo(card.id)
        let unshipped = repo?.unshipped ?? 0
        return VStack(alignment: .leading, spacing: 1) {
            Text(repo?.version.map { "v" + $0 } ?? "–").font(Theme.rounded(20, .semibold))
            HStack(spacing: 4) {
                Text("on develop").foregroundStyle(Theme.faint)
                if unshipped > 0 {
                    Text("· \(unshipped) to ship").foregroundStyle(Theme.amber)
                }
            }
            .font(Theme.plain(11))
        }
        .help(repo.map(RepoWords.help) ?? "")
    }

    /// The newest install on the card's phones; a Mac app shows its Mac install instead.
    private var installedFigure: some View {
        let installs = model.installs(card)
        let phones = card.devices.filter { $0.hasPrefix("iPhone") }
        let devices = phones.isEmpty ? card.devices.filter { $0 == "Mac" } : phones
        let newest = devices.compactMap { installs[$0] }.max { $0.date < $1.date }
        return figure(newest?.version ?? "–", phones.isEmpty && !devices.isEmpty ? "on Mac" : "on phones")
    }

    /// No known price at all reads "set price", never "$0". Hover or click opens the breakdown.
    private var costFigure: some View {
        let cost = model.cost(card)
        let unknown = cost.perMonth == 0 && cost.missing > 0
        let spent = model.history(card).total
        let caption = spent == 0 ? period.words : "\(period.words) · \(Money.text(spent)) so far"
        return Button {
            model.panel = .appCosts
        } label: {
            figure(unknown ? "set price" : Money.text(cost.perMonth, period), caption, valueColor: unknown ? Theme.amber : Theme.text)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pointer)
        .onHover { inside in
            if inside, model.panel == nil { model.panel = .appCosts }
        }
        .panelPopover(.appCosts) { AppCostPopover(card: card) }
    }

    private var sinceLooked: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("SINCE YOU LOOKED").font(Theme.plain(10, .bold)).tracking(1.4).foregroundStyle(accent)
            if since.isEmpty {
                Text("Nothing new").font(Theme.plain(12)).foregroundStyle(Theme.faint)
            }
            // Apple's on-device model sums the lines up; marked so it never reads as Serhii's own text.
            if let summary = SinceSummaries.shared.summary(app: card.name, lines: since) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: "sparkles").font(Theme.plain(10)).foregroundStyle(accent)
                    Text(summary).font(Theme.plain(12.5, .semibold)).foregroundStyle(Theme.strong)
                        .lineLimit(1)
                }
                .help(summary + "\nSummary by Apple Intelligence on this Mac")
                .transition(.opacity)
                .padding(.bottom, 2)
            }
            ForEach(Array(since.prefix(3).enumerated()), id: \.offset) { index, line in
                Text(line.text).font(Theme.plain(12)).foregroundStyle(Theme.sub).lineLimit(1)
                    .staggerIn(index + 3, step: 0.12, rise: 0, grow: 1)
            }
        }
        .frame(width: 290, alignment: .leading)
        .padding(.leading, 18)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.hair).frame(width: 1) }
    }
}
