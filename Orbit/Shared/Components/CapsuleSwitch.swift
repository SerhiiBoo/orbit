import SwiftUI

/// A quiet capsule of options in Orbit's own look; the system segmented control turned the accent blue.
struct CapsuleSwitch<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    @Namespace private var space

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                Button {
                    withAnimation(Motion.hover) { selection = option }
                } label: {
                    Text(title(option))
                        .font(Theme.plain(11, selection == option ? .semibold : .regular))
                        .foregroundStyle(selection == option ? Theme.ink : Theme.sub)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background {
                            if selection == option {
                                Capsule().fill(Theme.ink.opacity(0.13))
                                    .matchedGeometryEffect(id: "selection", in: space)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.pointer)
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.ink.opacity(0.05)))
        .overlay(Capsule().stroke(Theme.hair))
        .fixedSize()
        .accessibilityElement(children: .contain)
    }
}
