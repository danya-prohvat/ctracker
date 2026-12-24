import SwiftUI

/// Settings → General → "Apple Health": a value row like Reminders and
/// iCloud sync (`On` / `Off` + chevron, no switch on the root — user decision
/// 2026-11-12) that pushes `HealthSettingsView`. On a device without Apple
/// Health the row says so instead of offering a switch that cannot work.
struct HealthSettingsRow: View {
    let settings: UserSettings

    /// Per-device flag in UserDefaults (`HealthSyncPrefs`), so the value
    /// follows the switch on the pushed screen at once.
    @AppStorage(HealthSyncPrefs.enabledKey) private var isOn = false

    var body: some View {
        NavigationLink {
            HealthSettingsView(settings: settings)
        } label: {
            SettingsRowLabel(
                icon: "heart.fill", tint: Theme.tileRose, title: "Apple Health",
                subtitle: HealthSync.isAvailable ? nil : Text("Not available on this device"),
                value: HealthSync.isAvailable ? (isOn ? Text("On") : Text("Off")) : nil
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ZStack {
        AppBackground()
        HealthSettingsRow(settings: UserSettings())
            .glassCard(cornerRadius: Theme.cornerRadius)
            .padding(20)
    }
}
