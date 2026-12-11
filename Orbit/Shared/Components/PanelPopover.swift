import SwiftUI

/// A native popover bound to one `Panel` of the model. Snapshot runs draw panels inline
/// (`SnapshotPanels`), because a popover is its own window and isn't in the snapshot.
struct PanelPopover<Popover: View>: ViewModifier {
    @Environment(AppModel.self) private var model
    let panel: Panel
    var edge: Edge = .bottom
    @ViewBuilder let popover: () -> Popover

    func body(content: Content) -> some View {
        content.popover(isPresented: isPresented, arrowEdge: edge, content: popover)
    }

    private var isPresented: Binding<Bool> {
        Binding(
            get: { !model.isSnapshot && model.panel == panel },
            set: { shown in
                if shown {
                    model.panel = panel
                } else if model.panel == panel {
                    model.panel = nil
                }
            }
        )
    }
}

extension View {
    func panelPopover<Popover: View>(_ panel: Panel, edge: Edge = .bottom, @ViewBuilder _ popover: @escaping () -> Popover) -> some View {
        modifier(PanelPopover(panel: panel, edge: edge, popover: popover))
    }
}
