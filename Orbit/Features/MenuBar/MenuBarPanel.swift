import AppKit
import OrbitCore
import SwiftUI

/// The menu bar panel: today's brief, heads-up flags, steps waiting on Serhii and the cards' own actions.
struct MenuBarPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    static let width: CGFloat = 360
    static let maxWaiting = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if !flagged.isEmpty { section("Heads up") { ForEach(flagged, id: \.card.id) { headsUpRow($0.card, $0.flags) } } }
            if !waiting.isEmpty { section("Waiting on you") { ForEach(waiting, id: \.card.id) { waitingRow($0.card, $0.step) } } }
            if !deployable.isEmpty { section("Actions") { ForEach(deployable) { actionRow($0) } } }
            if flagged.isEmpty, waiting.isEmpty, deployable.isEmpty {
                Text("Nothing needs you right now").font(Theme.plain(12)).foregroundStyle(Theme.faint)
            }
            footer
        }
        .padding(16)
        .frame(width: Self.width, alignment: .leading)
        .task { await model.refreshRepos() }
    }

    // MARK: Data

    private var active: [Card] { model.orderedCards.filter { $0.status == .active } }

    private var flagged: [(card: Card, flags: [HeadsUpFlag])] {
        model.orderedCards.compactMap { card in
            let flags = model.headsUp(card)
            return flags.isEmpty ? nil : (card, flags)
        }
    }

    private var waiting: [(card: Card, step: Step)] {
        active.compactMap { card in
            card.openSteps.first { $0.owner == .you }.map { (card, $0) }
        }
        .prefix(Self.maxWaiting).map { $0 }
    }

    private var deployable: [Card] { active.filter { !$0.actions.isEmpty } }

    // MARK: Parts

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Orbit").font(Theme.rounded(17, .bold))
                Spacer()
                Button("Open") { open(model.route) }
                    .buttonStyle(.pointer)
                    .font(Theme.plain(12, .medium))
                    .foregroundStyle(Theme.sub)
            }
            if let brief = TodayBrief.shared.brief(model.orderedCards) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: "sparkles").foregroundStyle(Theme.confirm)
                    Text(brief).foregroundStyle(Theme.strong).lineLimit(2)
                }
                .font(Theme.plain(12))
                .help(brief + "\nSummary by Apple Intelligence on this Mac")
            }
        }
    }

    private func section(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased()).font(Theme.plain(10, .bold)).tracking(1.2).foregroundStyle(Theme.faint)
                .padding(.bottom, 2)
            rows()
        }
    }

    private func headsUpRow(_ card: Card, _ flags: [HeadsUpFlag]) -> some View {
        rowButton(card) {
            VStack(alignment: .leading, spacing: 3) {
                Text(card.name).font(Theme.plain(13, .semibold))
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(flags) { HeadsUpLine(flags: [$0]) }
                }
            }
        }
    }

    private func waitingRow(_ card: Card, _ step: Step) -> some View {
        rowButton(card) {
            VStack(alignment: .leading, spacing: 1) {
                Text(card.name).font(Theme.plain(11)).foregroundStyle(Theme.faint)
                Text(step.title).font(Theme.plain(13, .medium)).lineLimit(1)
            }
        }
    }

    private func actionRow(_ card: Card) -> some View {
        let runner = model.runner(card.id)
        return HStack(alignment: .top, spacing: 10) {
            AppIconView(card: card, size: 20)
            VStack(alignment: .leading, spacing: 6) {
                Text(card.name).font(Theme.plain(13, .semibold)).lineLimit(1)
                if runner.state == .idle {
                    HStack(spacing: 6) {
                        ForEach(card.actions.prefix(3), id: \.id) { action in
                            Button { run(card, action) } label: {
                                Pill(title: action.title, icon: ActionButtonRow.symbol(action), size: 11)
                            }
                            .buttonStyle(.pointer)
                            .help(action.run)
                        }
                    }
                } else {
                    runState(card, runner)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func runState(_ card: Card, _ runner: CommandRunner) -> some View {
        Button {
            open(.app(card.id))
            model.panel = .output
        } label: {
            switch runner.state {
            case .running(let line):
                HStack(spacing: 5) {
                    ProgressView().controlSize(.mini)
                    Text(line.isEmpty ? "Running…" : line).lineLimit(1)
                }
                .foregroundStyle(Theme.sub)
            case .finished(let ok, _):
                Label(ok ? "Done" : "Failed", systemImage: ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .foregroundStyle(ok ? Theme.toggleOn : Theme.alert)
            case .idle:
                EmptyView()
            }
        }
        .buttonStyle(.pointer)
        .font(Theme.plain(11, .medium))
    }

    private var footer: some View {
        HStack {
            Text("v" + AppInfo.version).font(Theme.plain(10)).foregroundStyle(Theme.faint)
            Spacer()
            Button("Quit Orbit") { NSApp.terminate(nil) }
                .buttonStyle(.pointer)
                .font(Theme.plain(11, .medium))
                .foregroundStyle(Theme.sub)
        }
        .padding(.top, 4)
        .overlay(alignment: .top) { Rectangle().fill(Theme.hair).frame(height: 1).offset(y: -8) }
    }

    private func rowButton(_ card: Card, @ViewBuilder content: () -> some View) -> some View {
        Button { open(.app(card.id)) } label: {
            HStack(alignment: .top, spacing: 10) {
                AppIconView(card: card, size: 20)
                content()
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .contentShape(Rectangle())
            .hoverHighlight(cornerRadius: 8)
        }
        .buttonStyle(.pointer)
        .padding(.horizontal, -8)
    }

    // MARK: Actions

    /// An action approved for this exact text and folder runs from here; anything else opens the app
    /// page, where the approval sheet asks first.
    private func run(_ card: Card, _ action: CardAction) {
        if ActionApproval.isApproved(cardID: card.id, action: action, repo: card.repo, defaults: model.defaults) {
            model.requestRun(card.id, action)
        } else {
            open(.app(card.id))
            model.requestRun(card.id, action)
        }
    }

    /// A click here is Serhii asking for the window, so Orbit comes to the front.
    private func open(_ route: Route) {
        if model.route != route { model.panel = nil }
        model.route = route
        openWindow(id: OrbitApp.mainWindow)
        NSApp.activate()
    }
}
