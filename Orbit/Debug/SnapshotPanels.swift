#if DEBUG
import OrbitCore
import SwiftUI

/// In snapshot runs, the open popover or sheet drawn inline near its anchor, in the spike's box.
/// Real runs use native popovers and sheets, which are separate windows and miss the snapshot.
struct SnapshotPanels: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.isSnapshot, let panel = model.panel, let content = content(panel) {
            ZStack(alignment: .topLeading) {
                Color.black.opacity(panel.isSheet ? 0.45 : 0.25)
                content.view
                    .modifier(PopoverBox(radius: content.radius))
                    .offset(x: content.origin.x, y: content.origin.y)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private struct Placed {
        let view: AnyView
        let origin: CGPoint
        var radius: CGFloat = 20
    }

    /// Anchors measured on the 1440 × 900 window: sidebar 232, page margin 44, Now 290, Next 330, gaps 28.
    private func content(_ panel: Panel) -> Placed? {
        let card = model.route.cardID.flatMap(model.card)
        switch panel {
        case .totals:
            return Placed(view: AnyView(AllCostPopover()), origin: CGPoint(x: 14, y: 300))
        case .appCosts:
            guard let card else { return nil }
            return Placed(view: AnyView(AppCostPopover(card: card)), origin: CGPoint(x: 800, y: 172))
        case .step(let title):
            guard let card, let step = card.openSteps.first(where: { $0.title == title }) else { return nil }
            return Placed(view: AnyView(StepPopover(card: card, step: step)), origin: CGPoint(x: 936, y: 300), radius: 22)
        case .pathStep(let title):
            guard let card, let step = card.steps.first(where: { $0.title == title }) else { return nil }
            return Placed(view: AnyView(StepPopover(card: card, step: step)), origin: CGPoint(x: 300, y: 330), radius: 22)
        case .addLink:
            guard let card else { return nil }
            return Placed(view: AnyView(AddLinkPopover(card: card)), origin: CGPoint(x: 996, y: 596), radius: 22)
        case .moreLinks:
            guard let card else { return nil }
            return Placed(view: AnyView(AllLinksPopover(card: card)), origin: CGPoint(x: 620, y: 140), radius: 16)
        case .notes:
            guard let card else { return nil }
            return Placed(view: AnyView(NotesEditor(card: card)), origin: CGPoint(x: 1016, y: 470))
        case .skipped:
            guard let card = card ?? (model.route == .shared ? model.store.shared : nil) else { return nil }
            return Placed(view: AnyView(SkippedPopover(lines: card.skipped)), origin: CGPoint(x: 1000, y: 470))
        case .cap(let title):
            guard let card else { return nil }
            return Placed(view: AnyView(CapSheet(card: card, newTitle: title)), origin: CGPoint(x: 606, y: 230), radius: 16)
        case .approve(let actionID):
            guard let card, let action = card.actions.first(where: { $0.id == actionID }) else { return nil }
            return Placed(view: AnyView(ApprovalSheet(card: card, action: action)), origin: CGPoint(x: 600, y: 260), radius: 16)
        case .output:
            guard let card else { return nil }
            return Placed(view: AnyView(OutputSheet(runner: model.runner(card.id))), origin: CGPoint(x: 500, y: 200), radius: 16)
        case .media:
            guard let card else { return nil }
            guard case .media(let name) = panel else { return nil }
            let sheet = MediaSheet(card: card, previewName: .constant(name)) {}
                .frame(width: 920, height: 680)
            return Placed(view: AnyView(sheet), origin: CGPoint(x: 260, y: 110), radius: 16)
        case .keys:
            guard let card else { return nil }
            return Placed(view: AnyView(KeysSheet(card: card)), origin: CGPoint(x: 290, y: 90), radius: 16)
        // The share popover needs the page's filter, so the history page draws it itself.
        case .addStep, .shareCosts:
            return nil
        }
    }
}

private extension Panel {
    var isSheet: Bool {
        switch self {
        case .cap, .approve, .output, .moreLinks, .media, .keys: true
        default: false
        }
    }
}
#endif
