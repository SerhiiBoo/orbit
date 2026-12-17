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
        let data = HistoryData(model: model, appID: appID)
        VStack(alignment: .leading, spacing: 22) {
            if let totals = data.totals {
                header(totals)
                chips(data.lines)
                tile(totals, data: data)
                cards(data.lines, months: totals.first.months(to: totals.now), now: totals.now)
            } else {
                header(nil)
                chips(data.lines)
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
        #if DEBUG
        // `-route history/<id>/<month|total>/share` opens the share popover. Snapshots can't draw
        // a popover window, so it is drawn over the page under the share button instead.
        .onAppear {
            if LaunchOptions.current.route?.hasSuffix("/share") == true { model.panel = .shareCosts }
        }
        .overlay(alignment: .topTrailing) {
            if model.isSnapshot, model.panel == .shareCosts, let totals = data.totals {
                let months = totals.months(range)
                let pick = selected ?? totals.latestSpent(in: totals.first.months(to: totals.now))
                CostSharePanel(content: CostShareContent(data: data, totals: totals, months: months, mode: splitMode, month: pick))
                    .modifier(PopoverBox())
                    .fixedSize()
                    .padding(.top, 170)
                    .padding(.trailing, 300)
            }
        }
        #endif
    }

    // MARK: Header

    @ViewBuilder
    private func chips(_ lines: [HistoryLine]) -> some View {
        if !lines.isEmpty {
            HistoryAppChips(lines: lines, selection: $appID).padding(.top, -8)
        }
    }

    private func header(_ totals: HistoryTotals?) -> some View {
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

    private func tile(_ totals: HistoryTotals, data: HistoryData) -> some View {
        let shown = totals.months(range)
        let pick = selected ?? totals.latestSpent(in: totals.first.months(to: totals.now))
        let app = data.app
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
                    CostShareButton(
                        content: CostShareContent(data: data, totals: totals, months: shown, mode: splitMode, month: pick)
                    )
                }
                GlowLineChart(
                    values: shown.map { ($0, totals.amount($0)) },
                    colors: app.map { [$0.color] } ?? [GlowLineChart.violet, GlowLineChart.pink],
                    selected: Binding(get: { pick }, set: { selected = $0 })
                )
                .frame(height: 290)
            }
            MonthSplit(
                title: app == nil ? "By app" : "By service", lines: data.split,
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
    private func change(_ totals: HistoryTotals, _ month: Month) -> some View {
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
