import SwiftUI
import SwiftData
import UIKit

/// Pushed from Settings → General → Apple Health (release 1.1). The main
/// switch (off by default, free), the "add activity calories" switch, and a
/// plain account of what is written and what is read.
///
/// Whether sync is on is a fact of this device — HealthKit permission is
/// granted per device — so it lives in UserDefaults (`HealthSyncPrefs`), not
/// in the synced `UserSettings`. Switching on asks for access; if saving
/// calories is refused the switch stays off and an alert leads to Settings,
/// the same standard as denied notifications in `RemindersSettingsView`.
/// Only the documented Settings URL is opened — the Health app has no
/// public URL scheme.
struct HealthSettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    let settings: UserSettings

    @AppStorage(HealthSyncPrefs.enabledKey) private var syncOn = false
    /// The system permission sheet is up — a second tap must not ask again.
    @State private var isAsking = false
    @State private var showDenied = false
    @State private var todayKey = DayKey.today

    private var isAvailable: Bool { HealthSync.isAvailable }
    private var isOn: Bool { isAvailable && syncOn }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                toggleCard
                    .padding(.top, 8)
                if isAvailable {
                    note(Text("Keeps your food, weight and activity in step with the Health app."))
                } else {
                    note(Text("Apple Health isn't available on this device."), color: Theme.warning)
                }

                HealthActivityCard(settings: settings, syncOn: isOn, dayKey: todayKey)
                    .padding(.top, 10)
                note(Text("Your calorie goal already includes your usual activity level. If you're very active, you may prefer to turn this off."))

                GoalsSectionCaption("How it works")
                    .padding(.top, 14)
                HealthHowItWorksCard()
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .contentColumn()
        }
        .contentMargins(.bottom, 110, for: .scrollContent)
        .background(AppBackground())
        .hidesFloatingTabBar()
        .detailNavBar(title: Text("Apple Health"), onBack: { dismiss() })
        .onPossibleDayChange { todayKey = DayKey.today }
        .alert("Health access is off", isPresented: $showDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("To sync, allow Calorie Tracker to save calories: Settings → Privacy & Security → Health.")
        }
    }

    // MARK: - Pieces

    // Same shape as every other switch row: explicit label + hidden-label
    // Toggle (the app switch style draws only the switch).
    private var toggleCard: some View {
        HStack(spacing: 12) {
            SettingsRowIcon(systemName: "heart.fill", tint: Theme.tileRose)
            Text("Apple Health")
                .font(.callout)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 0)
            Toggle(isOn: syncBinding) { Text("Apple Health") }
                .labelsHidden()
                .tint(Theme.accent)
                .disabled(!isAvailable || isAsking)
        }
        .settingsIconRowPadding()
        .glassCard(cornerRadius: Theme.cornerRadius)
    }

    private func note(_ text: Text, color: Color = Theme.textTertiary) -> some View {
        text
            .font(.caption)
            .foregroundStyle(color)
            .padding(.horizontal, 6)
    }

    // MARK: - Switch

    private var syncBinding: Binding<Bool> {
        Binding(
            get: { isOn },
            set: { newValue in
                guard newValue else {
                    HealthSync.disable()
                    return
                }
                isAsking = true
                Task {
                    // `.enabled` flips the stored flag, and with it the switch.
                    if await HealthSync.enable(in: context) == .denied {
                        showDenied = true
                    }
                    isAsking = false
                }
            }
        )
    }
}

#Preview {
    NavigationStack {
        HealthSettingsView(settings: UserSettings())
    }
    .modelContainer(PreviewData.container)
}

#Preview("Dark") {
    NavigationStack {
        HealthSettingsView(settings: UserSettings())
    }
    .modelContainer(PreviewData.container)
    .preferredColorScheme(.dark)
}

#Preview("Arabic") {
    NavigationStack {
        HealthSettingsView(settings: UserSettings())
    }
    .modelContainer(PreviewData.container)
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
