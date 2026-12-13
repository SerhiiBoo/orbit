import SwiftUI

/// The button row at the bottom of every sheet: an optional hint on the left, then Cancel and the
/// main button, flush with the content's right edge. Return presses the main button, Esc cancels
/// (or closes, when there is no Cancel).
struct SheetFooter: View {
    var hint: String?
    var cancel: String?
    let primary: String
    var accent: Color = Theme.ink
    var onCancel: () -> Void = {}
    let onPrimary: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let hint {
                Text(hint).font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
            Spacer(minLength: 12)
            if let cancel {
                Button(action: onCancel) { Pill(title: cancel) }
                    .buttonStyle(.pointer)
                    .keyboardShortcut(.cancelAction)
            }
            Button(action: onPrimary) { Pill(title: primary, filled: true, accent: accent) }
                .buttonStyle(.pointer)
                .keyboardShortcut(.defaultAction)
        }
        .onExitCommand { if cancel == nil { onPrimary() } }
    }
}
