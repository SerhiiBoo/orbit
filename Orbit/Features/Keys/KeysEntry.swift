import OrbitCore
import SwiftUI

/// "3 missing / keys" in the app header: red while any key is missing. Opens the Keys sheet.
struct KeysFigure: View {
    @Environment(AppModel.self) private var model
    let card: Card

    var body: some View {
        if let keys = model.keys.keys(card.id), keys.manifest != nil {
            Button { model.panel = .keys } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text(value(keys)).font(Theme.rounded(20, .semibold)).foregroundStyle(color(keys))
                    Text(caption(keys)).font(Theme.plain(11)).foregroundStyle(Theme.faint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.pointer)
            .help("Keys from secrets.yml")
        }
    }

    private func value(_ keys: KeysCenter.AppKeys) -> String {
        if keys.missing > 0 { return "\(keys.missing) missing" }
        if keys.toPush > 0 { return "\(keys.toPush) to push" }
        return "\(keys.rows.count) keys"
    }

    private func caption(_ keys: KeysCenter.AppKeys) -> String {
        keys.missing > 0 || keys.toPush > 0 ? "keys · \(keys.rows.count) in all" : "all pushed"
    }

    private func color(_ keys: KeysCenter.AppKeys) -> Color {
        if keys.missing > 0 { return Theme.alert }
        if keys.toPush > 0 { return Theme.amber }
        return Theme.text
    }
}

/// The app's keys over its page.
struct KeysSheet: View {
    @Environment(AppModel.self) private var model
    let card: Card

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScrollView {
                KeysList(card: card)
            }
            .scrollBounceBehavior(.basedOnSize)
            SheetFooter(
                hint: "Values stay in this Mac's Keychain · agents add keys to secrets.yml in the repo",
                primary: "Done"
            ) { model.panel = nil }
        }
        .padding(22)
        .foregroundStyle(Theme.text)
        .frame(width: 860, height: 640, alignment: .top)
    }
}

/// Every app's keys on one page: apps with a secrets.yml first, missing keys first.
struct KeysPageView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let cards = model.cards.filter { $0.repo != nil }
        let listed = cards.filter { model.keys.keys($0.id)?.manifest != nil }
            .sorted { (model.keys.keys($0.id)?.missing ?? 0) > (model.keys.keys($1.id)?.missing ?? 0) }
        let without = cards.filter { model.keys.keys($0.id)?.manifest == nil }
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 28) {
                Text("Keys").font(Theme.rounded(40, .bold))
                ForEach(listed) { card in
                    VStack(alignment: .leading, spacing: 10) {
                        Button { model.route = .app(card.id) } label: {
                            HStack(spacing: 10) {
                                AppIconView(card: card, size: 26)
                                Text(card.name).font(Theme.rounded(17, .semibold))
                            }
                        }
                        .buttonStyle(.pointer)
                        KeysList(card: card, showsTitle: false, compact: true)
                    }
                }
                if !without.isEmpty {
                    Text("No secrets.yml yet: " + without.map(\.name).joined(separator: ", "))
                        .font(Theme.plain(12)).foregroundStyle(Theme.faint)
                }
            }
            .padding(.horizontal, 44)
            .padding(.top, 92)
            .padding(.bottom, 24)
            .frame(maxWidth: 1100, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.never)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea(.container, edges: .top)
    }
}
