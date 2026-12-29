import OrbitCore
import SwiftUI

/// Ring, name and state; figures (on develop, on phones, per month, keys).
struct AppHeader: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let accent: Color
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        // One row of figures only when the whole name and 280 pt of state text fit next to it.
        ViewThatFits(in: .horizontal) {
            row { figureRow }
            row { figureGrid }
        }
    }

    private func row(@ViewBuilder figures: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 22) {
            ProgressRing(done: card.doneSteps.count, total: card.steps.count, accent: accent)
            title
            Spacer(minLength: 12)
            figures()
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                AppIconView(card: card, size: 44)
                Text(card.name).font(Theme.rounded(40, .bold)).lineLimit(1)
            }
            Text(card.state).font(Theme.plain(16)).foregroundStyle(Theme.state).lineLimit(2)
                .frame(idealWidth: 280, alignment: .leading)
        }
    }

    private var figureRow: some View {
        HStack(spacing: 36) {
            developFigure
            installedFigure
            costFigure
            KeysFigure(card: card)
        }
        .fixedSize()
    }

    private var figureGrid: some View {
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
            GridRow { developFigure; installedFigure }
            GridRow { costFigure; KeysFigure(card: card) }
        }
        .fixedSize()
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

    /// No known price at all reads "set price", never "$0". A click opens the breakdown.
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
        .panelPopover(.appCosts) { AppCostPopover(card: card) }
    }
}
