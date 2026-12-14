import SwiftUI

enum MenuBarSetting {
    static let key = "orbit.showMenuBar"
}

struct SettingsView: View {
    @AppStorage(MenuBarSetting.key) private var showMenuBar = true

    var body: some View {
        Form {
            Section {
                Toggle("Show Orbit in the menu bar", isOn: $showMenuBar)
            } footer: {
                Text("With it off, open Orbit from the Dock.")
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Version", value: AppInfo.version)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
    }
}
