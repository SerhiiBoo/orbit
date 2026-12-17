import SwiftUI

/// A row of chips, "All apps" then one per app, that narrows the Cost history page to one app.
struct HistoryAppChips: View {
    let lines: [HistoryLine]
    @Binding var selection: String?

    @Namespace private var space

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                chip("All apps", color: nil, id: nil)
                ForEach(lines) { line in
                    chip(line.name, color: line.color, id: line.id)
                }
            }
            .padding(1)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Show app")
    }

    private func chip(_ title: String, color: Color?, id: String?) -> some View {
        let on = selection == id
        return Button {
            withAnimation(Motion.settle) { selection = id }
        } label: {
            HStack(spacing: 7) {
                if let color {
                    RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
                }
                Text(title).font(Theme.plain(12.5, on ? .semibold : .medium))
            }
            .foregroundStyle(on ? Theme.ink : Theme.sub)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background {
                if on {
                    Capsule().fill(Theme.ink.opacity(0.13)).matchedGeometryEffect(id: "chip", in: space)
                }
            }
            .background(Capsule().fill(Theme.ink.opacity(0.04)))
            .overlay(Capsule().stroke(Theme.hair))
            .contentShape(Capsule())
        }
        .buttonStyle(.pointer)
    }
}
