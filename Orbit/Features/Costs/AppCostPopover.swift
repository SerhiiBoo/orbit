import OrbitCore
import SwiftUI

/// What one app has cost so far and costs now: a month chart, its own services (prices, starts,
/// stops and bills editable here) and its part of the shared ones.
struct AppCostPopover: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var editing: String?
    @State private var billing: String?
    @State private var showsStopped = false
    @State private var adding = false
    @State private var newName = ""
    @State private var newPurpose = ""
    @State private var newFrom = Month.current()
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        let cost = model.cost(card)
        let history = model.history(card)
        let now = Month.current()
        let stopped = card.services.filter { $0.stopped.map { $0 <= now } ?? false }
        PopoverContent(width: 460) {
            header(cost, history)
            HStack {
                Spacer()
                PeriodSwitch()
            }
            .padding(.top, 6)
            if let first = history.first {
                AppCostChart(history: history, first: first, now: now).padding(.top, 12)
            }
            let missing = cost.own.filter { $0.perMonth == nil }.count
            CostSectionTitle(title: "Own", trailing: missing > 0 ? "\(missing) without a price" : nil)
            if card.services.isEmpty {
                Text("No services yet").font(Theme.plain(12)).foregroundStyle(Theme.faint).padding(.vertical, 5)
            }
            ForEach(Array(card.services.enumerated()), id: \.offset) { _, service in
                if !stopped.contains(service) {
                    CostRow(name: service.name, detail: service.purpose) { ownTrailing(service, history) }
                        .contextMenu { rowMenu(service) }
                }
            }
            ForEach(history.services.filter { $0.billsOnly && $0.sharedID == nil }, id: \.name) { row in
                CostRow(name: row.name, detail: "bills only") { billsOnlyTrailing(row) }
                    .contextMenu { Button("+ bill") { billing = row.name } }
            }
            if !cost.shares.isEmpty {
                CostSectionTitle(title: "Shared · \(card.name)'s part")
                ForEach(Array(cost.shares.enumerated()), id: \.offset) { _, item in
                    CostRow(name: item.name, detail: item.note ?? item.purpose) {
                        SoFarLabel(total: soFar(history, shared: item.name)) { PriceLabel(perMonth: item.perMonth) }
                    }
                }
            }
            if !stopped.isEmpty { stoppedFold(stopped, history) }
            footer
        }
        .onAppear(perform: openDraft)
    }

    // MARK: Header

    /// Spent so far once any month has a cost; before that, what the known prices add up to.
    @ViewBuilder
    private func header(_ cost: AppCost, _ history: AppHistory) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("\(card.name) costs").font(Theme.plain(16, .semibold))
            Spacer()
            if let first = history.first {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Money.text(history.total)).font(Theme.rounded(20, .bold))
                    Text("spent since \(first.words)").font(Theme.plain(11)).foregroundStyle(Theme.faint)
                }
            } else {
                Text(Money.text(cost.perMonth, period)).font(Theme.rounded(20, .bold))
                Text("\(period.suffix) known").font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
        }
    }

    // MARK: Rows

    @ViewBuilder
    private func ownTrailing(_ service: ServiceLine, _ history: AppHistory) -> some View {
        if editing == service.name {
            PriceField(price: service.price, draft: model.draft.isEmpty ? nil : model.draft) { price, from in
                editing = nil
                model.draft = ""
                if price != service.price {
                    Task { await model.edit(card.id, .changePrice(service: service.name, price, from: from)) }
                }
            } onCancel: {
                editing = nil
            }
        } else if billing == service.name {
            billField(service.name)
        } else {
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: 6) {
                    if hasBills(service.name) { BillChip { billing = service.name } }
                    Button { editing = service.name } label: { PriceLabel(perMonth: service.price.perMonth, set: service.price) }
                        .buttonStyle(.pointer)
                        .help("Set the price")
                }
                if service.start == nil {
                    setStart(service)
                } else {
                    Text("\(Money.text(soFar(history, own: service.name))) so far").font(Theme.plain(10)).foregroundStyle(Theme.faint)
                }
            }
        }
    }

    @ViewBuilder
    private func billsOnlyTrailing(_ row: ServiceMonths) -> some View {
        if billing == row.name {
            billField(row.name)
        } else {
            SoFarLabel(total: row.total) { BillChip { billing = row.name } }
        }
    }

    /// Amber "set start": a menu of months; the pick is the month the service started.
    private func setStart(_ service: ServiceLine) -> some View {
        Menu {
            MonthMenuItems { month in
                Task { await model.edit(card.id, .setStart(service: service.name, month)) }
            }
        } label: {
            Text("set start").font(Theme.plain(10.5, .semibold)).foregroundStyle(Theme.amber)
        }
        .menuStyle(.button)
        .buttonStyle(.pointer)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("When this service started")
    }

    @ViewBuilder
    private func rowMenu(_ service: ServiceLine) -> some View {
        Button("+ bill") { billing = service.name }
        if service.stopped == nil {
            Menu("Stopped") {
                MonthMenuItems { month in
                    Task { await model.edit(card.id, .stopService(service: service.name, month)) }
                }
            }
        }
    }

    private func billField(_ key: String) -> some View {
        BillField { amount, month in
            billing = nil
            model.logBill(card.id, Bill(month: month, key: key, amount: amount))
        } onCancel: {
            billing = nil
        }
    }

    /// "N stopped · names · $X so far"; a click shows the stopped services.
    @ViewBuilder
    private func stoppedFold(_ stopped: [ServiceLine], _ history: AppHistory) -> some View {
        let total = stopped.reduce(Decimal(0)) { $0 + soFar(history, own: $1.name) }
        Button {
            withAnimation(Motion.settle) { showsStopped.toggle() }
        } label: {
            HStack {
                Text("\(stopped.count) stopped · \(stopped.map(\.name).joined(separator: ", "))")
                    .font(Theme.plain(12)).foregroundStyle(Theme.sub).lineLimit(1)
                Image(systemName: showsStopped ? "chevron.up" : "chevron.down").font(Theme.plain(9)).foregroundStyle(Theme.faint)
                Spacer()
                Text("\(Money.text(total)) so far").font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pointer)
        .padding(.top, 10)
        if showsStopped {
            ForEach(Array(stopped.enumerated()), id: \.offset) { _, service in
                CostRow(name: service.name, detail: service.stopped.map { "stopped \($0.words)" } ?? service.purpose) {
                    Text("\(Money.text(soFar(history, own: service.name))) so far").font(Theme.plain(12)).foregroundStyle(Theme.sub)
                }
                .opacity(0.6)
            }
        }
    }

    private func hasBills(_ key: String) -> Bool {
        model.store.bills[card.id]?.contains { $0.key == key } ?? false
    }

    private func soFar(_ history: AppHistory, own name: String) -> Decimal {
        history.services.first { $0.sharedID == nil && !$0.billsOnly && $0.name == name }?.total ?? 0
    }

    private func soFar(_ history: AppHistory, shared name: String) -> Decimal {
        history.services.first { $0.sharedID != nil && $0.name == name }?.total ?? 0
    }

    // MARK: Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle().fill(Theme.ink.opacity(0.08)).frame(height: 1).padding(.top, 12)
            if adding { newServiceFields }
            HStack(spacing: 6) {
                Button {
                    adding.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                        Text("Add service")
                    }
                }
                .buttonStyle(.pointer)
                Spacer()
                Button("Edit shared in Shared") {
                    model.panel = nil
                    model.route = .shared
                }
                .buttonStyle(.pointer)
                .foregroundStyle(Theme.faint)
            }
            .font(Theme.plain(12, .medium))
            .foregroundStyle(Theme.sub)
            .padding(.top, 10)
        }
    }

    private var newServiceFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Service", text: $newName).textFieldStyle(.roundedBorder)
            HStack(spacing: 6) {
                TextField("What it is for", text: $newPurpose)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addService)
                MonthPicker(month: $newFrom)
            }
        }
        .font(Theme.plain(12))
        .padding(.top, 10)
    }

    private func addService() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let purpose = newPurpose.trimmingCharacters(in: .whitespaces)
        let service = ServiceLine(name: name, purpose: purpose, price: .unknown, start: newFrom)
        Task {
            guard await model.edit(card.id, .addService(service)) else { return }
            newName = ""
            newPurpose = ""
            newFrom = Month.current()
            adding = false
        }
    }

    /// A debug route can open with a price already typed into the first service without one.
    private func openDraft() {
        guard editing == nil, !model.draft.isEmpty else { return }
        editing = card.services.first { $0.price == .unknown }?.name
    }
}

/// The app's last 12 months as a glow line, with the year's sum and monthly average under it.
private struct AppCostChart: View {
    let history: AppHistory
    let first: Month
    let now: Month

    var body: some View {
        let yearAgo = now.adding(-11)
        // A line needs two points, even for an app that started this month.
        let start = min(max(first, yearAgo), now.adding(-1))
        let lastTwelve = history.sum(yearAgo...now)
        VStack(alignment: .leading, spacing: 6) {
            GlowLineChart(values: start.months(to: now).map { ($0, history.months[$0] ?? 0) })
                .frame(height: 90)
            HStack {
                Text("last 12 months \(Money.text(lastTwelve)) · about \(Money.text(lastTwelve / 12)) / mo")
                Spacer()
                Text("\(now.shortName) so far, plan price").foregroundStyle(Theme.faint)
            }
            .font(Theme.plain(11)).foregroundStyle(Theme.sub)
        }
    }
}
