import AppKit
import OrbitCore
import SwiftUI

/// The menu bar panel. Apps that need Serhii (a step of his, or a heads-up flag) come first, in a tile
/// with their step, flags and actions; the rest sit below in one-line rows.
struct MenuBarPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    static let width: CGFloat = 380

    var body: some View {
        let data = MenuData(model: model, openWindow: openWindow)
        let needs = data.active.filter { needsYou($0) }
        let others = data.active.filter { !needsYou($0) }
        let renewals = model.renewals
        VStack(alignment: .leading, spacing: 14) {
            header(data)
            rings(data)
            if let brief = data.brief {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "sparkles").foregroundStyle(data.glowColor)
                    Text(brief).foregroundStyle(Theme.strong).lineLimit(2)
                }
                .font(Theme.plain(12.5))
                .help(brief + "\nSummary by Apple Intelligence on this Mac")
            }
            if !renewals.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(renewals.enumerated()), id: \.offset) { RenewalLine(renewal: $0.element, size: 12.5) }
                }
            }
            if !needs.isEmpty {
                tile("Needs you", trailing: "\(needs.count)") {
                    ForEach(Array(needs.enumerated()), id: \.element.id) { index, card in
                        if index > 0 { hairline }
                        needRow(data, card)
                    }
                }
            }
            if !others.isEmpty {
                tile("Moving along", trailing: nil) {
                    ForEach(Array(others.enumerated()), id: \.element.id) { index, card in
                        if index > 0 { hairline }
                        otherRow(data, card)
                    }
                }
            }
            footer
        }
        .padding(16)
        .frame(width: Self.width, alignment: .leading)
        .background(alignment: .topLeading) {
            Glow(color: data.glowColor, radius: 260).offset(x: -200, y: -300)
        }
        .clipped()
        .task { await model.refreshRepos() }
    }

    private func needsYou(_ card: Card) -> Bool {
        card.openSteps.first?.owner == .you || !model.headsUp(card).isEmpty
    }

    private var hairline: some View { Rectangle().fill(Theme.hair).frame(height: 1).padding(.leading, 38) }

    private func header(_ data: MenuData) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Today").font(Theme.rounded(20, .bold))
            Text(Clock.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(Theme.plain(12)).foregroundStyle(Theme.faint)
            Spacer()
            Button { data.open(model.route) } label: {
                HStack(spacing: 4) {
                    Text("Open")
                    Image(systemName: "arrow.up.right")
                }
                .font(Theme.plain(11, .semibold))
                .foregroundStyle(Theme.strong)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(Capsule().fill(Theme.ink.opacity(0.08)))
            }
            .buttonStyle(.pointer)
        }
    }

    /// Each active app's ring; a dot marks a phone build that expires soon or has expired.
    private func rings(_ data: MenuData) -> some View {
        HStack(spacing: 10) {
            ForEach(data.active) { card in
                Button { data.open(.app(card.id)) } label: {
                    ZStack(alignment: .topTrailing) {
                        ZStack {
                            ProgressRing(done: card.doneSteps.count, total: card.steps.count,
                                         accent: Color(cardAccent: card.accent), size: 40, lineWidth: 2.5, showsLabel: false)
                            AppIconView(card: card, size: 30)
                        }
                        if let color = model.headsUp(card).first(where: { $0.id.hasPrefix("expiry-") })?.color {
                            Circle().fill(color).frame(width: 10, height: 10)
                                .overlay(Circle().stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 2))
                        }
                    }
                    .hoverPop()
                }
                .buttonStyle(.pointer)
                .help(card.name + " · \(card.doneSteps.count) of \(card.steps.count) steps")
            }
            Spacer(minLength: 0)
        }
    }

    private func tile(_ title: String, trailing: String?, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(title: title.uppercased(), size: 10, trailing: trailing)
            VStack(alignment: .leading, spacing: 0) { rows() }
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 14).fill(Theme.tileFill))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.tileStroke))
        }
    }

    private func needRow(_ data: MenuData, _ card: Card) -> some View {
        let flags = model.headsUp(card)
        let step = card.openSteps.first
        return Button { data.open(.app(card.id)) } label: {
            HStack(alignment: .top, spacing: 10) {
                AppIconView(card: card, size: 28)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(card.name).font(Theme.plain(13, .semibold)).lineLimit(1)
                        Spacer(minLength: 4)
                        MenuActionButtons(data: data, card: card)
                    }
                    if let step {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Image(systemName: OwnerGlyph.symbol(step.owner))
                                .foregroundStyle(step.owner == .you ? Color(cardAccent: card.accent) : Theme.faint)
                            Text(step.title).lineLimit(2)
                        }
                        .font(Theme.plain(12.5, step.owner == .you ? .medium : .regular))
                        .foregroundStyle(step.owner == .you ? Theme.text : Theme.sub)
                    }
                    if !flags.isEmpty {
                        ViewThatFits(in: .horizontal) {
                            FlagChips(flags: flags)
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(flags) { FlagChips(flags: [$0]) }
                            }
                        }
                        .padding(.top, 1)
                    }
                }
            }
            .padding(8)
            .contentShape(Rectangle())
            .hoverHighlight(cornerRadius: 10)
        }
        .buttonStyle(.pointer)
    }

    private func otherRow(_ data: MenuData, _ card: Card) -> some View {
        Button { data.open(.app(card.id)) } label: {
            HStack(spacing: 10) {
                AppIconView(card: card, size: 22)
                Text(card.name).font(Theme.plain(12.5, .semibold)).lineLimit(1).fixedSize()
                if let step = card.openSteps.first {
                    Text(step.title).font(Theme.plain(12)).foregroundStyle(Theme.sub).lineLimit(1)
                } else {
                    Text("All done").font(Theme.plain(12)).foregroundStyle(Theme.faint)
                }
                Spacer(minLength: 0)
                MenuActionButtons(data: data, card: card)
            }
            .padding(.horizontal, 8).padding(.vertical, 7)
            .contentShape(Rectangle())
            .hoverHighlight(cornerRadius: 10)
        }
        .buttonStyle(.pointer)
    }

    private var footer: some View {
        HStack {
            Text("Orbit " + AppInfo.version).font(Theme.plain(10)).foregroundStyle(Theme.faint)
            Spacer()
            Button {
                openSettings()
                NSApp.activate()
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.pointer)
            .font(Theme.plain(11, .medium))
            .foregroundStyle(Theme.sub)
            .help("Settings")
            .padding(.trailing, 8)
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.pointer)
                .font(Theme.plain(11, .medium))
                .foregroundStyle(Theme.sub)
        }
        .padding(.top, 2)
    }
}

/// What the panel shows, and the clicks its parts share.
@MainActor
struct MenuData {
    let model: AppModel
    let openWindow: OpenWindowAction

    var active: [Card] { model.orderedCards.filter { $0.status == .active } }
    /// Read from the cache only; the Overview asks the model.
    var brief: String? { TodayBrief.shared.brief(model.orderedCards) }
    var glowColor: Color { model.focusCard.map { Color(cardAccent: $0.accent) } ?? Theme.confirm }

    /// An action approved for this exact text and folder runs from here; anything else opens the app
    /// page, where the approval sheet asks first.
    func run(_ card: Card, _ action: CardAction) {
        if !ActionApproval.isApproved(cardID: card.id, action: action, repo: card.repo, defaults: model.defaults) {
            open(.app(card.id))
        }
        model.requestRun(card.id, action)
    }

    /// A click here is Serhii asking for the window, so Orbit comes to the front.
    func open(_ route: Route) {
        if model.route != route { model.panel = nil }
        model.route = route
        openWindow(id: OrbitApp.mainWindow)
        NSApp.activate()
    }

    func showOutput(_ card: Card) {
        open(.app(card.id))
        model.panel = .output
    }
}

/// Flags as small tinted capsules.
struct FlagChips: View {
    let flags: [HeadsUpFlag]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(flags) { flag in
                HStack(spacing: 4) {
                    Image(systemName: flag.symbol)
                    Text(flag.text).lineLimit(1)
                }
                .font(Theme.plain(11, .semibold))
                .foregroundStyle(flag.color == Theme.sub ? Theme.strong : flag.color)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill((flag.color == Theme.sub ? Theme.ink : flag.color).opacity(0.14)))
                .fixedSize()
                .help(flag.help)
            }
        }
    }
}

/// The card's actions as small round buttons; while one runs, its progress, then its result.
struct MenuActionButtons: View {
    @Environment(AppModel.self) private var model
    let data: MenuData
    let card: Card

    var body: some View {
        let runner = model.runner(card.id)
        HStack(spacing: 5) {
            switch runner.state {
            case .idle:
                ForEach(card.actions.prefix(3), id: \.id) { action in
                    Button { data.run(card, action) } label: {
                        Image(systemName: ActionButtonRow.symbol(action))
                            .font(Theme.plain(11, .semibold))
                            .frame(width: 24, height: 22)
                            .background(Circle().fill(Theme.ink.opacity(0.08)))
                    }
                    .buttonStyle(.pointer)
                    .help(action.title)
                }
            case .running(let line):
                Button { data.showOutput(card) } label: {
                    HStack(spacing: 5) {
                        ProgressView().controlSize(.mini)
                        Text(line.isEmpty ? "Running…" : line).lineLimit(1)
                    }
                    .font(Theme.plain(11)).foregroundStyle(Theme.sub)
                    .frame(maxWidth: 150, alignment: .trailing)
                }
                .buttonStyle(.pointer)
            case .finished(let ok, _):
                Button { data.showOutput(card) } label: {
                    Image(systemName: ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
                        .foregroundStyle(ok ? Theme.toggleOn : Theme.alert)
                }
                .buttonStyle(.pointer)
                .help(ok ? "Done. Click for the output." : "Failed. Click for the output.")
            }
        }
    }
}
