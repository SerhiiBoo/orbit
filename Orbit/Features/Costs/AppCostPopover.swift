import OrbitCore
import SwiftUI

/// What one app costs: its own services (prices editable here) and its part of the shared ones.
struct AppCostPopover: View {
    @Environment(AppModel.self) private var model
    let card: Card
    @State private var editing: String?
    @State private var adding = false
    @State private var newName = ""
    @State private var newPurpose = ""
    @AppStorage(CostPeriod.key) private var period: CostPeriod = .month

    var body: some View {
        let cost = model.cost(card)
        PopoverContent(width: 430) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(card.name) costs").font(Theme.plain(16, .semibold))
                Spacer()
                Text(Money.text(cost.perMonth, period)).font(Theme.rounded(20, .bold))
                    .contentTransition(.numericText())
                Text("\(period.suffix) known").font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
            .animation(Motion.settle, value: period)
            HStack {
                Spacer()
                PeriodSwitch()
            }
            .padding(.top, 6)
            let missing = cost.own.filter { $0.perMonth == nil }.count
            CostSectionTitle(title: "Own", trailing: missing > 0 ? "\(missing) without a price" : nil)
            if card.services.isEmpty {
                Text("No services yet").font(Theme.plain(12)).foregroundStyle(Theme.faint).padding(.vertical, 5)
            }
            ForEach(Array(card.services.enumerated()), id: \.offset) { _, service in
                CostRow(name: service.name, detail: service.purpose) { ownPrice(service) }
            }
            if !cost.shares.isEmpty {
                CostSectionTitle(title: "Shared · \(card.name)'s part")
                ForEach(Array(cost.shares.enumerated()), id: \.offset) { _, item in
                    CostRow(name: item.name, detail: item.note ?? item.purpose) { PriceLabel(perMonth: item.perMonth) }
                }
            }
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
        .onAppear(perform: openDraft)
    }

    @ViewBuilder
    private func ownPrice(_ service: ServiceLine) -> some View {
        if editing == service.name {
            PriceField(price: service.price, draft: model.draft.isEmpty ? nil : model.draft) { price in
                editing = nil
                model.draft = ""
                if price != service.price { Task { await model.edit(card.id, .setPrice(service: service.name, price)) } }
            } onCancel: {
                editing = nil
            }
        } else {
            Button { editing = service.name } label: { PriceLabel(perMonth: service.price.perMonth, set: service.price) }
                .buttonStyle(.pointer)
                .help("Set the price")
        }
    }

    private var newServiceFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Service", text: $newName).textFieldStyle(.roundedBorder)
            TextField("What it is for", text: $newPurpose)
                .textFieldStyle(.roundedBorder)
                .onSubmit(addService)
        }
        .font(Theme.plain(12))
        .padding(.top, 10)
    }

    private func addService() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let purpose = newPurpose.trimmingCharacters(in: .whitespaces)
        Task {
            guard await model.edit(card.id, .addService(ServiceLine(name: name, purpose: purpose, price: .unknown))) else { return }
            newName = ""
            newPurpose = ""
            adding = false
        }
    }

    /// A debug route can open with a price already typed into the first service without one.
    private func openDraft() {
        guard editing == nil, !model.draft.isEmpty else { return }
        editing = card.services.first { $0.price == .unknown }?.name
    }
}
