import SwiftUI
import SwiftData

/// Settings tab root (spec §5, §9): flat background, native collapsing large
/// title, section captions and cards with icon tiles (restyle 2026-11-12:
/// no switches on the root, Units inside General, Delete in its own "Data"
/// section, version + build in the footer). On top sits the Pro row
/// (`SettingsProRow`, 2026-12-24), hidden while the purchase status is unknown.
/// All behavior (gating, scheduling, delete flow) lives in the section cards.
struct SettingsHomeView: View {
    @Environment(\.modelContext) private var context

    @Query private var settingsList: [UserSettings]

    @State private var showPaywall = false
    @State private var debugShowGoals = false
    @State private var debugShowHealth = false

    init() {}

    private var settings: UserSettings? { settingsList.first }

    var body: some View {
        NavigationStack {
            Group {
                if let settings {
                    content(settings)
                } else {
                    Color.clear
                }
            }
            .background(AppBackground())
            .largeTitleScreen("Settings")
            .navigationDestination(isPresented: $debugShowGoals) { GoalsView() }
            .navigationDestination(isPresented: $debugShowHealth) {
                if let settings { HealthSettingsView(settings: settings) }
            }
        }
        .task {
            #if DEBUG
            // Launch with `-openGoals 1` to jump straight to Goals & nutrients.
            if UserDefaults.standard.bool(forKey: "openGoals") { debugShowGoals = true }
            // `-openPaywall 1` opens the paywall sheet (screenshots on emulators).
            if UserDefaults.standard.bool(forKey: "openPaywall") { showPaywall = true }
            // `-openHealth 1` jumps straight to Settings → Apple Health.
            if UserDefaults.standard.bool(forKey: "openHealth") { debugShowHealth = true }
            #endif
        }
        .onAppear {
            if settingsList.isEmpty {
                _ = UserSettings.current(in: context)
                try? context.save()
            }
        }
    }

    // MARK: - Content

    private func content(_ settings: UserSettings) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Takes no room while the purchase status is unknown.
                SettingsProRow(settings: settings) { showPaywall = true }

                caption("My goals")
                    .padding(.top, 2)
                SettingsGoalsCard(settings: settings)

                caption("General")
                    .padding(.top, 14)
                SettingsGeneralCard(settings: settings)

                caption("About")
                    .padding(.top, 14)
                SettingsAboutCard()
                Text("Data from Open Food Facts")
                    .font(.caption)
                    .foregroundStyle(Theme.textQuaternary)
                    .padding(.horizontal, 6)
                    .padding(.top, 8)

                caption("Data")
                    .padding(.top, 14)
                SettingsDeleteCard(settings: settings)

                #if DEBUG
                caption("Test")
                    .padding(.top, 14)
                SettingsTestCard(settings: settings)
                #endif

                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .contentColumn()
        }
        .contentMargins(.bottom, 110, for: .scrollContent)
        .adaptiveSheet(isPresented: $showPaywall) {
            PaywallView(placement: .settings)
        }
    }

    // MARK: - Pieces

    private func caption(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.footnote)
            .textCase(.uppercase)
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, 6)
            .padding(.bottom, 8)
    }

    // Product name + numbers: nothing to translate, hence verbatim.
    private var footer: some View {
        Text(verbatim: "Calorie Tracker \(appVersion) (\(buildNumber))")
            .font(.caption)
            .foregroundStyle(Theme.textQuaternary)
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
    }

    private var appVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? "1.0"
    }

    private var buildNumber: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "1"
    }
}

#Preview {
    SettingsHomeView()
        .modelContainer(PreviewData.container)
}

#Preview("Dark") {
    SettingsHomeView()
        .modelContainer(PreviewData.container)
        .preferredColorScheme(.dark)
}
