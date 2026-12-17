import OrbitCore
import SwiftUI

/// What all apps spent, month by month: header figures, the total line with the selected month
/// split by app, then one card per app.
struct HistoryPageView: View {
    @Environment(AppModel.self) private var model
    @State private var range: HistoryRange = .all
    @State private var selected: Month?
    /// The one app the header, chart and split show; nil shows all apps.
    @State private var appID: String?
    @State private var splitMode: SplitMode = .month

    private static let maxCardsInRow = 6

    init() {
        #if DEBUG
        // `-route history/<id>[/total]` opens the page narrowed to that app (`all` for every app).
        let parts = LaunchOptions.current.route?.split(separator: "/").map(String.init) ?? []
        if parts.count >= 2, parts[0] == "history" { _appID = State(initialValue: parts[1]) }
        if parts.count >= 3, parts[2] == "total" { _splitMode = State(initialValue: .total) }
        #endif
    }

    var body: some View {
        let lines = self.lines
        let app = lines.first { $0.id == appID }
        let shown = app.map { [$0] } ?? lines
        let unassigned = app == nil ? self.unassigned : [:]
        let now = Month.current()
        VStack(alignment: .leading, spacing: 22) {
            if let first = (shown.compactMap(\.first) + unassigned.keys).min() {
                let totals = Totals(lines: shown, unassigned: unassigned, first: first, now: now)
                header(totals)
                chips(lines)
                tile(totals, split: app.map(serviceLines) ?? lines, app: app)
                cards(lines, months: first.months(to: now), now: now)
            } else {
                header(nil)
                chips(lines)
                Text("No costs with a start month yet.")
                    .font(Theme.plain(13)).foregroundStyle(Theme.faint)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 44)
        .padding(.top, 92)
        .padding(.bottom, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .topLeading) {
            Glow(color: GlowLineChart.violet, radius: 460).offset(x: -300, y: -420)
                .allowsHitTesting(false)
        }
        .clipped()
        .ignoresSafeArea(.container, edges: .top)
        .onChange(of: appID) { selected = nil }
    }

    // MARK: Data

    /// Each app as its costs popover counts it: own services plus its part of the shared ones.
    private var lines: [HistoryLine] {
        model.histories.compactMap { history in
            guard let card = model.card(history.cardID) else { return nil }
            return HistoryLine(id: card.id, name: card.name, color: Color(cardAccent: card.accent), months: history.months)
        }
    }

    /// Shared costs in months when no app was active, so the totals still count every shared service once.
    private var unassigned: [Month: Decimal] {
        var left = model.sharedHistory.months
        for history in model.histories {
            for service in history.services where service.sharedID != nil {
                for (month, amount) in service.amounts { left[month, default: 0] -= amount }
            }
        }
        // Split shares (25 / 3) leave tiny leftovers, so round to cents before dropping empty months.
        return left.mapValues(Self.cents).filter { $0.value != 0 }
    }

    /// One app's services, each a shade of the app's colour, for the "By service" split.
    private func serviceLines(_ app: HistoryLine) -> [HistoryLine] {
        let services = model.histories.first { $0.cardID == app.id }?.services.filter { $0.total != 0 }.sorted { $0.total > $1.total } ?? []
        return services.enumerated().map { index, service in
            HistoryLine(
                id: "\(index)-\(service.name)", name: service.name,
                color: app.color.opacity(max(0.3, 1 - 0.2 * Double(index))), months: service.amounts
            )
        }
    }

    private static func cents(_ value: Decimal) -> Decimal {
        var value = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 2, .plain)
        return rounded
    }

    // MARK: Header

    @ViewBuilder
    private func chips(_ lines: [HistoryLine]) -> some View {
        if !lines.isEmpty {
            HistoryAppChips(lines: lines, selection: $appID).padding(.top, -8)
        }
    }

    private func header(_ totals: Totals?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 30) {
            Text("Cost history").font(Theme.rounded(40, .bold))
            Spacer()
            if let totals {
                let yearAgo = totals.now.adding(-11)
                let lastTwelve = totals.sum(yearAgo...totals.now)
                // Spending younger than a year averages over the months it has run.
                let months = max(1, max(totals.first, yearAgo).months(to: totals.now).count)
                figure(Money.text(totals.sum(totals.first...totals.now)), "spent since \(totals.first.words)")
                figure(Money.text(lastTwelve), "last 12 months")
                figure(Money.text(lastTwelve / Decimal(months)), "per month, average")
            }
        }
    }

    private func figure(_ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(Theme.rounded(20, .semibold))
            Text(caption).font(Theme.plain(11)).foregroundStyle(Theme.faint)
        }
    }

    // MARK: Main tile

    private func tile(_ totals: Totals, split: [HistoryLine], app: HistoryLine?) -> some View {
        let shown = totals.months(range)
        let pick = selected ?? totals.latestSpent(in: totals.first.months(to: totals.now))
        return HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pick.longWords).font(Theme.plain(12, .semibold)).foregroundStyle(Theme.sub)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(Money.text(totals.amount(pick))).font(Theme.rounded(34, .bold))
                                .contentTransition(.numericText())
                            change(totals, pick)
                        }
                    }
                    Spacer()
                    CapsuleSwitch(options: HistoryRange.allCases, selection: $range) { $0.title(totals.now) }
                        .accessibilityLabel("Show months")
                }
                GlowLineChart(
                    values: shown.map { ($0, totals.amount($0)) },
                    colors: app.map { [$0.color] } ?? [GlowLineChart.violet, GlowLineChart.pink],
                    selected: Binding(get: { pick }, set: { selected = $0 })
                )
                .frame(height: 290)
            }
            MonthSplit(
                title: app == nil ? "By app" : "By service", lines: split,
                months: splitMode == .month ? [pick] : shown, mode: $splitMode
            )
            .frame(width: 240)
        }
        .animation(Motion.settle, value: pick)
        .padding(20)
        .frame(height: 400)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.tileFill))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.tileStroke))
        .onChange(of: range) {
            let months = totals.months(range)
            if !months.contains(pick) {
                selected = totals.latestSpent(in: months)
            }
        }
    }

    /// "+$12 vs Oct" in amber when the month cost more than the one before; quiet when it cost less.
    @ViewBuilder
    private func change(_ totals: Totals, _ month: Month) -> some View {
        let previous = month.adding(-1)
        let delta = totals.amount(month) - totals.amount(previous)
        if previous >= totals.first, delta != 0 {
            Text("\(delta > 0 ? "+" : "−")\(Money.text(abs(delta))) vs \(previous.shortName)")
                .font(Theme.plain(12, .semibold))
                .foregroundStyle(delta > 0 ? Theme.amber : Theme.sub)
        }
    }

    // MARK: Cards

    @ViewBuilder
    private func cards(_ lines: [HistoryLine], months: [Month], now: Month) -> some View {
        if lines.count > Self.maxCardsInRow {
            ScrollView(.horizontal) {
                HStack(spacing: 16) {
                    ForEach(lines) { card($0, months: months, now: now).frame(width: 250) }
                }
            }
            .scrollIndicators(.never)
        } else {
            HStack(spacing: 16) {
                ForEach(lines) { card($0, months: months, now: now) }
            }
        }
    }

    private func card(_ line: HistoryLine, months: [Month], now: Month) -> some View {
        HistoryAppCard(line: line, months: months, now: now) {
            model.panel = nil
            model.route = .appCosts(line.id)
        }
    }
}

/// Months the chart shows. View state only, never written to cards.
enum HistoryRange: CaseIterable, Hashable {
    case lastTwelve, thisYear, lastYear, all

    /// "12 months", "2026", "2025", "All".
    func title(_ now: Month) -> String {
        switch self {
        case .lastTwelve: "12 months"
        case .thisYear: String(now.year)
        case .lastYear: String(now.year - 1)
        case .all: "All"
        }
    }
}

/// All lines added up per month, from the first month with a cost through now.
private struct Totals {
    let first: Month
    let now: Month
    private let byMonth: [Month: Decimal]

    init(lines: [HistoryLine], unassigned: [Month: Decimal], first: Month, now: Month) {
        self.first = first
        self.now = now
        byMonth = Dictionary(uniqueKeysWithValues: first.months(to: now).map { month in
            (month, lines.reduce(unassigned[month] ?? 0) { $0 + $1.amount(month) })
        })
    }

    func amount(_ month: Month) -> Decimal { byMonth[month] ?? 0 }

    func sum(_ range: ClosedRange<Month>) -> Decimal {
        byMonth.filter { range.contains($0.key) }.values.reduce(0, +)
    }

    /// The range's months, from the first cost on; always two at least, so the line can draw.
    func months(_ range: HistoryRange) -> [Month] {
        let january = now.adding(1 - now.month)
        let (start, end): (Month, Month) = switch range {
        case .lastTwelve: (now.adding(-11), now)
        case .thisYear: (january, now)
        case .lastYear: (january.adding(-12), january.adding(-1))
        case .all: (first, now)
        }
        return min(max(start, first), end.adding(-1)).months(to: end)
    }

    /// The latest of these months with any spending, else the last of them.
    func latestSpent(in months: [Month]) -> Month {
        months.last { amount($0) > 0 } ?? months.last ?? now
    }
}

private extension Month {
    private static let longNames = [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December",
    ]

    /// "November 2026".
    var longWords: String { "\(Self.longNames[month - 1]) \(year)" }
}
