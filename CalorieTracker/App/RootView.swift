import SwiftUI
import SwiftData

enum AppTab: String {
    case today, calendar, trends, settings
}

struct RootView: View {
    /// Not private: the lifecycle extension (RootView+Lifecycle.swift) uses it.
    @Environment(\.modelContext) var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var settingsList: [UserSettings]
    /// Settings → General → Appearance; `.system` follows the device.
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system

    @State private var showOnboarding = false
    /// An onboarding question was answered — the iCloud probe keeps the flow.
    @State private var onboardingStarted = false
    @State private var postOnboardingPaywall = false
    /// Personalisation handed over by the finished onboarding (Stage 3).
    @State private var paywallContext: PaywallContext?
    @State private var tabBarHidden = false
    @State private var selectedTab: AppTab = {
        #if DEBUG
        // Launch with `-initialTab calendar|trends|settings` to open a specific tab.
        if let raw = UserDefaults.standard.string(forKey: "initialTab"),
           let tab = AppTab(rawValue: raw) {
            return tab
        }
        #endif
        return .today
    }()

    var body: some View {
        // A language that arrived through iCloud becomes this device's own
        // before any child renders (see `AppLanguage.adoptSynced`). No row
        // yet = no choice to adopt; with several rows after a merge, the one
        // that will be kept decides.
        let language = UserSettings.preferred(among: settingsList)
            .flatMap { AppLanguage.adoptSynced($0.languageCode) }
        ZStack(alignment: .bottom) {
            AppBackground()

            Group {
                switch selectedTab {
                case .today: TodayView()
                case .calendar: CalendarTabView()
                case .trends: TrendsView()
                case .settings: SettingsHomeView()
                }
            }
            // Adopted mid-session (an iCloud import): the tab is rebuilt, or
            // rows drawn before the switch keep units in the old language.
            .id(AppLanguage.adoptions)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Tab switch crossfades (branches use the default opacity transition).
            .animation(.easeInOut(duration: 0.2), value: selectedTab)
            .onPreferenceChange(TabBarHiddenPreferenceKey.self) { tabBarHidden = $0 }
            // Lets a screen switch tabs (the weekly summary opens Trends).
            .environment(\.selectTab) { selectedTab = $0 }

            if !tabBarHidden {
                FloatingTabBar(selection: $selectedTab)
                    .padding(.horizontal, 32)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: tabBarHidden)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .tint(Theme.accent)
        // Every Toggle in the app (sheets included) draws as the pure-SwiftUI
        // switch — the UISwitch-backed default drops quick taps on iOS 26.
        .toggleStyle(.appSwitch)
        // Dark theme (user decision 2026-11-11): nil follows the system, a
        // picked scheme applies to the whole window, sheets and covers included.
        .preferredColorScheme(appearance.colorScheme)
        // Scene-activation work lives in RootView+Lifecycle.swift.
        .onChange(of: scenePhase) { _, phase in handleScenePhase(phase) }
        // Follows RevenueCat's customer-info stream for the life of the root
        // view — renewals, refunds and Ask to Buy approvals land while the
        // app is open, not on the next activation (fixed 2026-10-15).
        .task { await observeEntitlement() }
        .onAppear {
            let settings = UserSettings.current(in: context)
            Seeder.seedIfRequested(context)
            HealthSync.start()
            #if DEBUG
            // `-weightSeedImported 1`: Apple Health readings between the weigh-ins.
            WeightDebug.seedImportedIfRequested(in: context)
            // Launch with `-seedScreenshotDay 1` to rebuild today as the fixed
            // App Store screenshot day (see ScreenshotSeeder).
            ScreenshotSeeder.seedIfRequested(context)
            // Launch with `-resetOnboarding 1` to re-run the first-launch flow,
            // or `-skipOnboarding 1` to force the main UI for verification.
            if UserDefaults.standard.bool(forKey: "resetOnboarding") {
                settings.onboardingCompleted = false
                settings.onboardingStep = 0
            }
            if UserDefaults.standard.bool(forKey: "skipOnboarding") {
                settings.onboardingCompleted = true
            }
            // `-debugPremium 1|0` pins premium for this launch, so locked and
            // unlocked states can be screenshotted without a purchase.
            if let pinned = UserDefaults.standard.string(forKey: "debugPremium") {
                PremiumGate.applyEntitlement(pinned == "1", settings: settings)
            }
            // `-debugSyncedLanguage uk`: the language arrives "from iCloud".
            AppLanguageDebug.changeSyncedLanguageIfRequested(in: context.container)
            #endif
            decideOnboarding(settings)
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            if let settings = settingsList.first {
                OnboardingFlow(settings: settings, onStarted: { onboardingStarted = true }) { paywall in
                    closeOnboarding(paywall: paywall)
                }
                .appLanguage(settings.languageCode)
            }
        }
        // Full-screen cover can't be swiped down: the paywall's X closes it.
        .fullScreenCover(isPresented: $postOnboardingPaywall) {
            PaywallView(placement: .onboarding, context: paywallContext).presentationLanguage()
        }
        // In-app language override takes effect immediately (locale + RTL);
        // AppleLanguages completes the switch on the next launch. Presented
        // covers/sheets inherit the locale but take `layoutDirection` from
        // UIKit, so each presentation root re-applies it (`presentationLanguage`).
        .appLanguage(language)
    }

    /// Finished or skipped — same exit (user decision 2026-07-21): Today
    /// shows for a beat, then the soft paywall slides up over it. Premium is
    /// checked at the moment of showing, not when the flow ends (fixed
    /// 2026-10-15): a restore or a late CloudKit import during the beat
    /// counts, and a premium user never sees the paywall.
    private func closeOnboarding(paywall: PaywallContext? = nil) {
        paywallContext = paywall
        showOnboarding = false
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !PremiumGate.isPremium(settings: UserSettings.current(in: context)) else { return }
            postOnboardingPaywall = true
        }
    }

    /// Onboarding shows at once; a reinstall is detected in the background
    /// (user decision 2026-10-01, replaces the blocking "Checking iCloud…"
    /// splash that made every new user wait 2–3 s). If the cloud store is
    /// open and the first CloudKit import brings back a finished onboarding
    /// or real data (`CloudRestoreProbe`), the still-open onboarding is
    /// dismissed and the soft paywall follows as usual (skipped for a
    /// restored premium) — unless the user already answered a question:
    /// then they finish the flow themselves (user decision 2026-10-01).
    /// No data / timeout → nothing happens.
    private func decideOnboarding(_ settings: UserSettings) {
        guard !settings.onboardingCompleted else { return }
        showOnboarding = true
        #if DEBUG
        // `-resetOnboarding 1` must always keep the flow, even on a device
        // whose iCloud account has data — the probe would dismiss it otherwise.
        if UserDefaults.standard.bool(forKey: "resetOnboarding") { return }
        #endif
        guard CloudSync.cloudStoreOpened else { return }
        Task {
            // Still open and untouched = the user hasn't started, finished
            // or skipped it themselves.
            guard await CloudRestoreProbe.waitForCloudData(in: context),
                  showOnboarding, !onboardingStarted else { return }
            // Re-resolve the singleton: the import may have merged in the
            // account's settings, and `current` keeps the completed one.
            let restored = UserSettings.current(in: context)
            restored.onboardingCompleted = true
            try? context.save()
            closeOnboarding()
        }
    }
}

#Preview {
    RootView()
        .modelContainer(PreviewData.container)
}
