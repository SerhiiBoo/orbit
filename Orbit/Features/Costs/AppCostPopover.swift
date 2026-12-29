import OrbitCore
import SwiftUI

/// What one app has cost so far and costs now: a month chart, its own services (prices, starts,
/// stops and bills editable here) and its part of the shared ones (starts and bills editable here).
struct AppCostPopover: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var editing: String?
    /// The row whose bill field is open: an own service's name, or `shared:<id>` for a shared one.
    @State private var billing: String?
    /// The own service whose name field is open.
    @State private var renaming: String?
    @State private var hovered: String?
    @State private var showsStopped = false
    @State private var adding = false
    @State private var newName = ""
    @State private var newPurpose = ""
    @State private var newPrice = "$"
    @State private var newYearly = false
    @State private var newFrom = Month.current()
    @State private var newPriceInvalid = false
    @FocusState private var newPriceFocused: Bool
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
                AppCostChart(history: history, first: first, now: now, billed: billedThisMonth(now)).padding(.top, 12)
            }
            let missing = cost.own.filter { $0.perMonth == nil }.count
            CostSectionTitle(title: "Own", trailing: missing > 0 ? "\(missing) without a price" : nil)
            if card.services.isEmpty {
                Text("No services yet").font(Theme.plain(12)).foregroundStyle(Theme.faint).padding(.vertical, 5)
            }
            ForEach(Array(card.services.enumerated()), id: \.offset) { _, service in
                if !stopped.contains(service) {
                    CostRow(name: service.name, detail: service.purpose, nameField: nameField(service)) { ownTrailing(service, history) }
                        .onHover { hover(service.name, $0) }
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
                    let line = model.store.shared?.services.first { $0.name == item.name }
                    CostRow(name: item.name, detail: item.note ?? item.purpose) { sharedTrailing(item, line, history) }
                        .onHover { hover(line?.sharedID.map(Self.sharedKey) ?? item.name, $0) }
                        .contextMenu {
                            if let id = line?.sharedID { Button("+ bill") { billing = Self.sharedKey(id) } }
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
            PriceField(
                price: service.price, draft: model.draft.isEmpty ? nil : model.draft,
                monthPrefix: service.start == nil ? "started" : "from"
            ) { price, from in
                editing = nil
                model.draft = ""
                if price != service.price {
                    Task { await model.edit(card.id, .changePrice(service: service.name, price, from: from)) }
                }
            } onCancel: {
                editing = nil
            }
        } else if billing == service.name {
            billField(cardID: card.id, key: service.name, row: service.name)
        } else {
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: 6) {
                    BillChip(shown: showsBill(service.name, cardID: card.id, row: service.name)) { billing = service.name }
                    Button { editing = service.name } label: { PriceLabel(perMonth: service.price.perMonth, set: service.price) }
                        .buttonStyle(.pointer)
                        .help("Set the price")
                }
                if service.start == nil {
                    SetStartMenu { month in
                        Task { await model.edit(card.id, .setStart(service: service.name, month)) }
                    }
                } else {
                    soFarText(soFar(history, own: service.name))
                }
            }
        }
    }

    @ViewBuilder
    private func billsOnlyTrailing(_ row: ServiceMonths) -> some View {
        if billing == row.name {
            billField(cardID: card.id, key: row.name, row: row.name)
        } else {
            SoFarLabel(total: row.total) { BillChip { billing = row.name } }
        }
    }

    /// The app's part of a shared service; its start and bills belong to the shared card.
    @ViewBuilder
    private func sharedTrailing(_ item: CostItem, _ line: ServiceLine?, _ history: AppHistory) -> some View {
        let id = line?.sharedID
        let key = id.map(Self.sharedKey)
        if let id, let key, billing == key {
            billField(cardID: OrbitFiles.sharedID, key: id, row: key)
        } else {
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: 6) {
                    if let id, let key {
                        BillChip(shown: showsBill(id, cardID: OrbitFiles.sharedID, row: key)) { billing = key }
                    }
                    PriceLabel(perMonth: item.perMonth)
                }
                if let line, line.start == nil {
                    SetStartMenu { month in
                        Task { await model.edit(OrbitFiles.sharedID, .setStart(service: line.name, month)) }
                    }
                } else {
                    soFarText(soFar(history, shared: item.name))
                }
            }
        }
    }

    private func nameField(_ service: ServiceLine) -> ServiceNameField? {
        guard renaming == service.name else { return nil }
        return ServiceNameField(name: service.name, cardID: card.id) { renaming = nil }
    }

    private func renameButton(_ service: ServiceLine) -> some View {
        Button("Rename") {
            editing = nil
            billing = nil
            renaming = service.name
        }
    }

    @ViewBuilder
    private func rowMenu(_ service: ServiceLine) -> some View {
        renameButton(service)
        Button("+ bill") { billing = service.name }
        if service.stopped == nil {
            Menu("Stopped") {
                MonthMenuItems { month in
                    Task { await model.edit(card.id, .stopService(service: service.name, month)) }
                }
            }
        }
    }

    /// `row` is the key the field is open under; `key` is what the bill line is logged by.
    private func billField(cardID: String, key: String, row: String) -> some View {
        BillField { amount, month in
            billing = nil
            Task { await model.logBill(cardID, Bill(month: month, key: key, amount: amount)) }
        } onCancel: {
            if billing == row { billing = nil }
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
                CostRow(
                    name: service.name, detail: service.stopped.map { "stopped \($0.words)" } ?? service.purpose,
                    nameField: nameField(service)
                ) {
                    stoppedTrailing(service, history)
                }
                .opacity([billing, renaming].contains(service.name) ? 1 : 0.6)
                .onHover { hover(service.name, $0) }
                .contextMenu {
                    renameButton(service)
                    Button("+ bill") { billing = service.name }
                }
            }
        }
    }

    /// A bill after the stop month still counts, so stopped services take bills too.
    @ViewBuilder
    private func stoppedTrailing(_ service: ServiceLine, _ history: AppHistory) -> some View {
        if billing == service.name {
            billField(cardID: card.id, key: service.name, row: service.name)
        } else {
            HStack(spacing: 6) {
                BillChip(shown: showsBill(service.name, cardID: card.id, row: service.name)) { billing = service.name }
                Text("\(Money.text(soFar(history, own: service.name))) so far").font(Theme.plain(12)).foregroundStyle(Theme.sub)
            }
        }
    }

    private func soFarText(_ total: Decimal) -> some View {
        Text("\(Money.text(total)) so far").font(Theme.plain(10)).foregroundStyle(Theme.faint)
    }

    // MARK: Row state

    private static func sharedKey(_ id: String) -> String { "shared:\(id)" }

    private func hover(_ row: String, _ inside: Bool) {
        if inside {
            hovered = row
        } else if hovered == row {
            hovered = nil
        }
    }

    /// "+ bill" shows on hover, and always once the service has a bill.
    private func showsBill(_ key: String, cardID: String, row: String) -> Bool {
        hovered == row || (model.store.bills[cardID]?.contains { $0.key == key } ?? false)
    }

    /// A bill for this month replaces the plan price, for this app's services or the shared ones it uses.
    private func billedThisMonth(_ now: Month) -> Bool {
        let own = model.store.bills[card.id]?.contains { $0.month == now } ?? false
        let shared = model.store.bills[OrbitFiles.sharedID]?.contains { $0.month == now && card.shared.contains($0.key) } ?? false
        return own || shared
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

    /// Name and price, then purpose and the month it started. An empty price adds it as "set price".
    private var newServiceFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                TextField("Service", text: $newName)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addService)
                AmountBox(text: $newPrice, invalid: newPriceInvalid, width: 40, focused: $newPriceFocused, onSubmit: addService)
                PeriodMenu(yearly: $newYearly)
            }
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
        let typed = newPrice.trimmingCharacters(in: .whitespaces)
        let price: Price
        if typed.isEmpty || typed == "$" {
            price = .unknown
        } else if let parsed = PriceField.price(typed, yearly: newYearly) {
            price = parsed
        } else {
            newPriceInvalid = true
            return
        }
        newPriceInvalid = false
        let purpose = newPurpose.trimmingCharacters(in: .whitespaces)
        let service = ServiceLine(name: name, purpose: purpose, price: price, start: newFrom)
        Task {
            guard await model.edit(card.id, .addService(service)) else { return }
            newName = ""
            newPurpose = ""
            newPrice = "$"
            newYearly = false
            newFrom = Month.current()
            adding = false
        }
    }

    /// A debug route can open with a price already typed into the first service without one,
    /// or (`app/<id>/costs/edit|rename|bill|stopped`) with a row's price, name or bill field or the stopped fold open.
    private func openDraft() {
        #if DEBUG
        let parts = LaunchOptions.current.route?.split(separator: "/").map(String.init) ?? []
        if parts.count >= 4, parts[1] == card.id {
            let first = card.services.first { $0.stopped == nil }?.name
            switch parts[3] {
            case "edit": editing = first
            case "rename": renaming = first
            case "bill": billing = first
            case "stopped": showsStopped = true
            default: break
            }
            return
        }
        #endif
        guard editing == nil, !model.draft.isEmpty else { return }
        editing = card.services.first { $0.price == .unknown }?.name
    }
}

/// The app's last 12 months as a glow line, with the year's sum and monthly average under it.
private struct AppCostChart: View {
    let history: AppHistory
    let first: Month
    let now: Month
    /// This month has a logged bill, so its figure is no longer only the plan price.
    let billed: Bool

    var body: some View {
        let yearAgo = now.adding(-11)
        // A line needs two points, even for an app that started this month.
        let start = min(max(first, yearAgo), now.adding(-1))
        let lastTwelve = history.sum(yearAgo...now)
        // An app younger than a year averages over the months it has run.
        let months = max(1, max(first, yearAgo).months(to: now).count)
        VStack(alignment: .leading, spacing: 6) {
            GlowLineChart(values: start.months(to: now).map { ($0, history.months[$0] ?? 0) })
                .frame(height: 90)
            HStack {
                Text("last 12 months \(Money.text(lastTwelve)) · about \(Money.text(lastTwelve / Decimal(months))) / mo")
                Spacer()
                Text("\(now.shortName) so far, \(billed ? "billed" : "plan price")").foregroundStyle(Theme.faint)
            }
            .font(Theme.plain(11)).foregroundStyle(Theme.sub)
        }
    }
}
