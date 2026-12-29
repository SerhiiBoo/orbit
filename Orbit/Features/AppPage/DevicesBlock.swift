import OrbitCore
import SwiftUI

/// What build is on each device (newest install-log line), and the card's actions as buttons.
struct DevicesBlock: View {
    let card: Card
    let accent: Color
    let installs: [String: DeviceInstall]
    let actions: [CardAction]
    /// While a command runs or after it ended, its box replaces the buttons.
    let runner: CommandRunner
    let version: String?
    var nameWidth: CGFloat = 96
    let onRun: (CardAction) -> Void
    let onShowOutput: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "Devices")
            ForEach(card.devices, id: \.self) { device in
                row(device, installs[device])
            }
            if runner.state != .idle {
                RunningView(runner: runner, accent: accent, version: version, onShowOutput: onShowOutput)
                    .padding(.top, 6)
            } else if !actions.isEmpty {
                ActionButtonRow(actions: actions, accent: accent, onRun: onRun)
                    .padding(.top, 6)
            }
        }
    }

    private func row(_ device: String, _ install: DeviceInstall?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: DevicesBlock.symbol(device)).font(Theme.plain(13)).foregroundStyle(Theme.sub).frame(width: 18)
            Text(device).font(Theme.plain(13, .medium)).frame(width: nameWidth, alignment: .leading)
            Text(install.map { "\($0.version) · \($0.build)" } ?? "–")
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(Theme.strong)
                .contentTransition(.numericText())
                .animation(Motion.settle, value: install?.build)
            Spacer(minLength: 0)
            if let install {
                Text(DevicesBlock.when(device, install)).font(Theme.plain(11)).foregroundStyle(Theme.faint)
                if let status = BuildExpiry.status(device: device, install: install, now: Clock.now) {
                    Text(ExpiryWords.text(status))
                        .font(Theme.plain(11, ExpiryWords.isUrgent(status) ? .semibold : .regular))
                        .foregroundStyle(ExpiryWords.color(status))
                        .help("Free-team builds stop opening \(BuildExpiry.freeTeamDays) days after install.")
                }
            }
        }
        // The highlight reaches a little past the row without moving it.
        .padding(.horizontal, 8).padding(.vertical, 4)
        .hoverHighlight(cornerRadius: 8)
        .padding(.horizontal, -8).padding(.vertical, -4)
    }

    static func symbol(_ device: String) -> String {
        switch device {
        case "TestFlight": "airplane"
        case "Mac": "desktopcomputer"
        default: "iphone"
        }
    }

    /// "TestFlight · 1 Dec" on a phone, "uploaded 1 Dec" for the TestFlight row.
    static func when(_ device: String, _ install: DeviceInstall) -> String {
        let day = install.date.formatted(.dateTime.day().month(.abbreviated))
        if device == "TestFlight" { return "uploaded \(day)" }
        let channel = install.channel == "testflight" ? "TestFlight" : install.channel
        return "\(channel) · \(day)"
    }
}
