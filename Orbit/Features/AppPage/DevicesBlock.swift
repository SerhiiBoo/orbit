import OrbitCore
import SwiftUI

/// What build is on each device (newest install-log line), and the card's actions as buttons.
struct DevicesBlock: View {
    let card: Card
    let accent: Color
    let installs: [String: DeviceInstall]
    let actions: [CardAction]
    let onRun: (CardAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "Devices")
            ForEach(card.devices, id: \.self) { device in
                row(device, installs[device])
            }
            if !actions.isEmpty {
                HStack(spacing: 10) {
                    ForEach(Array(actions.enumerated()), id: \.offset) { index, action in
                        Button {
                            onRun(action)
                        } label: {
                            actionLabel(action, filled: index == 0)
                        }
                        .buttonStyle(.plain)
                        .help(action.run)
                    }
                }
                .padding(.top, 6)
            }
        }
    }

    private func row(_ device: String, _ install: DeviceInstall?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: DevicesBlock.symbol(device)).font(Theme.plain(13)).foregroundStyle(Theme.sub).frame(width: 18)
            Text(device).font(Theme.plain(13, .medium)).frame(width: 96, alignment: .leading)
            Text(install.map { "\($0.version) · \($0.build)" } ?? "–")
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(Theme.strong)
            Spacer()
            if let install {
                Text(DevicesBlock.when(device, install)).font(Theme.plain(11)).foregroundStyle(Theme.faint)
            }
        }
    }

    private func actionLabel(_ action: CardAction, filled: Bool) -> some View {
        HStack(spacing: 7) {
            Image(systemName: DevicesBlock.actionSymbol(action))
            Text(action.title)
        }
        .font(Theme.plain(12, .semibold))
        .foregroundStyle(filled ? Color.black : Theme.ink)
        .padding(.horizontal, 13).padding(.vertical, 6)
        .background(Capsule().fill(filled ? accent : Theme.ink.opacity(0.08)))
    }

    static func symbol(_ device: String) -> String {
        switch device {
        case "TestFlight": "airplane"
        case "Mac": "desktopcomputer"
        default: "iphone"
        }
    }

    static func actionSymbol(_ action: CardAction) -> String {
        let text = (action.id + " " + action.run + " " + action.title).lowercased()
        if text.contains("testflight") { return "paperplane.fill" }
        if text.contains("phone") || text.contains("deploy") { return "iphone.gen3" }
        return "play.fill"
    }

    /// "TestFlight · 1 Dec" on a phone, "uploaded 1 Dec" for the TestFlight row.
    static func when(_ device: String, _ install: DeviceInstall) -> String {
        let day = install.date.formatted(.dateTime.day().month(.abbreviated))
        if device == "TestFlight" { return "uploaded \(day)" }
        let channel = install.channel == "testflight" ? "TestFlight" : install.channel
        return "\(channel) · \(day)"
    }
}
