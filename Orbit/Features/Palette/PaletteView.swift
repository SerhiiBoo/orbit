import AppKit
import OrbitCore
import SwiftUI

/// ⌘K: one field over every app, link, service and open step. ↩ opens the link or the app,
/// ⌘↩ the app page, ⌘C copies the link, Esc closes.
struct PaletteView: View {
    @Environment(AppModel.self) private var model
    @State private var query = LaunchOptions.current.query ?? ""
    @State private var selected = 0
    @FocusState private var focused: Bool

    private var cards: [Card] { model.cards + (model.store.shared.map { [$0] } ?? []) }
    private var hits: [PaletteHit] { PaletteSearch.results(query: query, cards: cards) }

    var body: some View {
        let hits = hits
        ZStack(alignment: .top) {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture { close() }
            VStack(alignment: .leading, spacing: 0) {
                field
                Rectangle().fill(Theme.hair).frame(height: 1)
                list(hits)
                Rectangle().fill(Theme.hair).frame(height: 1)
                footer
            }
            .frame(width: 720)
            .background(RoundedRectangle(cornerRadius: 20).fill(Theme.palette))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.ink.opacity(0.14)))
            .shadow(color: .black.opacity(0.6), radius: 40, y: 20)
            .padding(.top, 120)
        }
        .background { shortcuts(hits) }
        // A focused field selects its text, which reads as a highlight in snapshots.
        .onAppear { focused = !model.isSnapshot }
        .onChange(of: query) { selected = 0 }
    }

    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(Theme.plain(18)).foregroundStyle(Theme.sub)
            TextField("Find an app, link, service or step", text: $query)
                .textFieldStyle(.plain)
                .font(Theme.plain(20, .medium))
                .focused($focused)
                .onSubmit { open(hits[safe: selected], appPage: false) }
            Text(count).font(Theme.plain(12)).foregroundStyle(Theme.faint)
        }
        .padding(18)
    }

    private var count: String {
        let total = PaletteSearch.matches(query: query, cards: cards).count
        return total == 1 ? "1 result" : "\(total) results"
    }

    private func list(_ hits: [PaletteHit]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(PaletteHit.Kind.allCases, id: \.self) { kind in
                let group = hits.enumerated().filter { $0.element.kind == kind }
                if !group.isEmpty {
                    Text(kind.rawValue.uppercased())
                        .font(Theme.plain(10, .heavy)).tracking(1.2).foregroundStyle(Theme.faint)
                        .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 4)
                    ForEach(group, id: \.element.id) { index, hit in
                        row(hit, highlighted: index == selected)
                            .contentShape(Rectangle())
                            .onTapGesture { open(hit, appPage: false) }.pointerStyle(.link)
                            .onHover { if $0 { selected = index } }
                    }
                }
            }
            if hits.isEmpty {
                Text("Nothing matches.").font(Theme.plain(13)).foregroundStyle(Theme.faint)
                    .padding(.horizontal, 18).padding(.vertical, 14)
            }
        }
        .padding(.bottom, 10)
    }

    private func row(_ hit: PaletteHit, highlighted: Bool) -> some View {
        let accent = Color(cardAccent: hit.accent)
        return HStack(spacing: 12) {
            icon(hit, accent: accent)
            VStack(alignment: .leading, spacing: 1) {
                Text(hit.title).font(Theme.plain(14, .semibold)).lineLimit(1)
                if !hit.sub.isEmpty {
                    Text(hit.sub).font(Theme.plain(11)).foregroundStyle(Theme.faint).lineLimit(1)
                }
            }
            Spacer()
            HStack(spacing: 5) {
                Circle().fill(accent).frame(width: 7, height: 7)
                Text(hit.appName).font(Theme.plain(11, .bold))
            }
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(accent.opacity(0.15)))
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10).fill(highlighted ? Theme.confirm.opacity(0.28) : Color.clear))
        .padding(.horizontal, 6)
    }

    @ViewBuilder
    private func icon(_ hit: PaletteHit, accent: Color) -> some View {
        if hit.kind == .apps {
            ZStack {
                RoundedRectangle(cornerRadius: 30 * 0.28).fill(accent.opacity(0.2))
                Text(String(hit.title.prefix(1))).font(Theme.rounded(14, .heavy)).foregroundStyle(accent)
            }
            .frame(width: 30, height: 30)
        } else {
            Monogram(name: hit.iconKey, size: 30)
        }
    }

    private var footer: some View {
        HStack(spacing: 16) {
            Text("↩ open")
            Text("⌘↩ open app page")
            Text("⌘C copy link")
            Spacer()
        }
        .font(Theme.plain(11, .medium))
        .foregroundStyle(Theme.sub)
        .padding(.horizontal, 18).padding(.vertical, 10)
    }

    /// Key handling as zero-size buttons: window key equivalents run before the field editor and the Edit menu.
    private func shortcuts(_ hits: [PaletteHit]) -> some View {
        ZStack {
            Button("") { selected = max(selected - 1, 0) }
                .keyboardShortcut(.upArrow, modifiers: [])
            Button("") { selected = min(selected + 1, max(hits.count - 1, 0)) }
                .keyboardShortcut(.downArrow, modifiers: [])
            Button("") { open(hits[safe: selected], appPage: true) }
                .keyboardShortcut(.return, modifiers: .command)
            Button("") { copy(hits[safe: selected]) }
                .keyboardShortcut("c", modifiers: .command)
            Button("") { close() }
                .keyboardShortcut(.cancelAction)
        }
        .buttonStyle(.pointer)
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func open(_ hit: PaletteHit?, appPage: Bool) {
        guard let hit else { return }
        if !appPage, let url = hit.url, SafeLink.isAllowed(url) {
            SafeLink.open(url)
        } else {
            model.panel = nil
            model.route = hit.cardID == OrbitFiles.sharedID ? .shared : .app(hit.cardID)
        }
        close()
    }

    private func copy(_ hit: PaletteHit?) {
        guard let url = hit?.url else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }

    private func close() {
        model.paletteShown = false
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
