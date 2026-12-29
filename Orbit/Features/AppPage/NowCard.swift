import OrbitCore
import SwiftUI

/// The first open step, big: owner, title, note, tick circle and its link button.
struct NowCard: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let accent: Color
    var width: CGFloat = 290
    /// Never flatter than 290 × 225; a longer step makes the card taller.
    private var minHeight: CGFloat { (width * 225 / 290).rounded() }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "Now", color: accent)
            if let step = card.openSteps.first {
                StepDrag(card: card, step: step) { content(step) }
            } else {
                AllDoneCard(card: card, accent: accent)
                    .frame(width: width, height: minHeight)
            }
        }
        .frame(width: width)
        .stepDrop(card: card, toOpenIndex: 0)
    }

    private func content(_ step: Step) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                OwnerGlyph(owner: step.owner, size: 12)
                if step.pinned { PinMark(size: 9) }
                Spacer()
                TickCircle(color: Theme.ink.opacity(0.8)) { Task { await model.toggleStep(card.id, title: step.title) } }
            }
            Text(step.title).font(Theme.rounded(22, .semibold)).lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            if let note = step.note {
                StepNote(note: note, maxLines: width > 330 ? 8 : 6)
            }
            Spacer(minLength: 0)
            if let link = step.link {
                StepLinkButton(card: card, url: link)
            }
        }
        .padding(20)
        .frame(minHeight: minHeight, alignment: .topLeading)
        .frame(width: width, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 22).fill(
            LinearGradient(colors: [accent.opacity(0.3), accent.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)
        ))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(accent.opacity(0.45)))
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .hoverLift(accent: accent, cornerRadius: 22, scale: 1.01)
    }
}

/// "Open Business ↗": named after the card's link with the same address, else the host.
struct StepLinkButton: View {
    let card: Card
    let url: URL

    var body: some View {
        let name = StepLinkButton.name(for: url, in: card)
        SafeLinkButton(url: url) {
            HStack(spacing: 8) {
                Monogram(name: name + " " + (url.host() ?? ""), size: 22)
                Text("Open \(name)").font(Theme.plain(13, .semibold)).lineLimit(1)
                Image(systemName: "arrow.up.right").font(Theme.plain(11))
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Capsule().fill(Theme.ink.opacity(0.1)))
        }
        .buttonStyle(.pointer)
    }

    static func name(for url: URL, in card: Card) -> String {
        if let link = card.links.first(where: { $0.url == url }) { return shortTitle(link.title) }
        return url.host()?.replacingOccurrences(of: "www.", with: "") ?? url.absoluteString
    }
}

/// The 📌 mark: Serhii placed this step himself.
struct PinMark: View {
    var size: CGFloat = 8

    var body: some View {
        Image(systemName: "pin.fill").font(Theme.plain(size)).foregroundStyle(Theme.sub)
    }
}
