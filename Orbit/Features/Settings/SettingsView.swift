import SwiftUI

/// Whether Orbit shows its menu bar item. An `@AppStorage` binding on `MenuBarExtra(isInserted:)`
/// spun the app's scene graph at 100% CPU once the Settings window opened, so the app reads this instead.
@MainActor
@Observable
final class MenuBarSetting {
    static let shared = MenuBarSetting()
    private static let key = "orbit.showMenuBar"

    var isShown: Bool {
        didSet {
            guard isShown != oldValue else { return }
            UserDefaults.standard.set(isShown, forKey: Self.key)
        }
    }

    private init() {
        isShown = UserDefaults.standard.object(forKey: Self.key) as? Bool ?? true
    }
}

struct SettingsView: View {
    @Bindable private var menuBar = MenuBarSetting.shared

    var body: some View {
        Form {
            Section {
                Toggle("Show Orbit in the menu bar", isOn: $menuBar.isShown)
            } footer: {
                Text("With it off, open Orbit from the Dock.")
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Version", value: AppInfo.version)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 220)
    }
}
