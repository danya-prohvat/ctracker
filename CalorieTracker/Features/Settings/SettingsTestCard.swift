#if DEBUG
import SwiftUI
import SwiftData

/// Debug-only "Test" card on the Settings root: runtime switches that mirror
/// the DEBUG launch arguments (premium override, sample data,
/// onboarding reset). The whole file is compiled out of release builds.
struct SettingsTestCard: View {
    @Environment(\.modelContext) private var context

    let settings: UserSettings

    @State private var seedNote: LocalizedStringKey?
    @State private var onboardingNote: LocalizedStringKey?
    @State private var showScheduled = false
    @State private var showSamplePaywall = false
    /// Bumped after a rating-request action so its notes re-read UserDefaults.
    @State private var reviewRefresh = 0
    /// The override itself, not the live premium flag: a fresh install shows
    /// it OFF even while a real subscription keeps premium on (user decision
    /// 2026-10-19). Same key `RootView.skipsEntitlementSync` reads.
    @AppStorage("debugPremiumOverride") private var premiumOverride = false

    var body: some View {
        VStack(spacing: 0) {
            premiumRow
            SettingsRowDivider()
            actionRow("Seed sample data", note: seedNote) {
                let count = Seeder.seedSampleData(context)
                seedNote = count > 0 ? "Seeded \(count) entries" : "Store not empty"
            }
            SettingsRowDivider()
            actionRow("Reset onboarding", note: onboardingNote) {
                settings.onboardingCompleted = false
                settings.onboardingStep = 0
                try? context.save()
                onboardingNote = "Restart the app"
            }
            SettingsRowDivider()
            actionRow(
                "Reset focuses",
                note: settings.keyNutrientIDs.isEmpty ? "None" : "\(settings.keyNutrientIDs.count) key"
            ) {
                settings.profileFocuses = []
                settings.keyNutrientIDs = []
                try? context.save()
            }
            SettingsRowDivider()
            actionRow("Show post-onboarding paywall with sample context", note: nil) {
                showSamplePaywall = true
            }
            SettingsRowDivider()
            actionRow("Scheduled notifications", note: nil) {
                showScheduled = true
            }
            SettingsRowDivider()
            actionRow("Test re-engagement (minutes)", note: nil) {
                ReengagementNotificationService
                    .scheduleTestSeriesMinutes(languageCode: settings.languageCode)
            }
            SettingsRowDivider()
            reviewRow("Review: add open day", counter: .openDays)
            SettingsRowDivider()
            reviewRow("Review: add logged day", counter: .loggedDays)
            SettingsRowDivider()
            reviewRow("Review: add green day", counter: .greenDays)
            SettingsRowDivider()
            actionRow("Review: add weight milestone", note: reviewWeightNote) {
                ReviewPromptService.debugAddWeightMilestone()
                reviewRefresh += 1
            }
            SettingsRowDivider()
            actionRow("Review: reset all", note: reviewPauseNote) {
                ReviewPromptService.debugResetAll()
                reviewRefresh += 1
            }
            SettingsRowDivider()
            actionRow("Scans: reset today", note: "Found today: \(ScanAllowance.foundToday.count)") {
                ScanAllowance.reset()
                reviewRefresh += 1
            }
        }
        .glassCard(cornerRadius: Theme.cornerRadius)
        .adaptiveSheet(isPresented: $showScheduled) {
            PendingNotificationsSheet()
        }
        .fullScreenCover(isPresented: $showSamplePaywall) {
            PaywallView(placement: nil, context: .sample).presentationLanguage()
        }
    }

    // MARK: - Rows

    private var premiumRow: some View {
        HStack(spacing: 12) {
            Text("Premium override")
                .font(.callout)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 0)
            Toggle(isOn: premiumBinding) { Text("Premium override") }
                .labelsHidden()
                .tint(Theme.accent)
        }
        .settingsRowPadding()
    }

    /// "3 · next 7" — or "7 · due" once a threshold waits for a request.
    private func reviewRow(_ title: LocalizedStringKey, counter: ReviewCounter) -> some View {
        _ = reviewRefresh
        let note: LocalizedStringKey = counter.hasPending
            ? "\(counter.count) · due"
            : "\(counter.count) · next \(counter.nextThreshold)"
        return actionRow(title, note: note) {
            ReviewPromptService.debugAddDay(counter)
            reviewRefresh += 1
        }
    }

    /// "2 of 4" — or "2 of 4 · due" while a milestone waits for a request
    /// and the current weight still holds it.
    private var reviewWeightNote: LocalizedStringKey {
        _ = reviewRefresh
        let reached = ReviewWeightProgress.reached
        let total = ReviewWeightProgress.goalReached
        return ReviewWeightProgress.hasPending(in: context)
            ? "\(reached) of \(total) · due" : "\(reached) of \(total)"
    }

    private var reviewPauseNote: LocalizedStringKey {
        _ = reviewRefresh
        guard let hours = ReviewPromptService.debugPauseHoursLeft else { return "No pause" }
        return "Pause \(hours) h"
    }

    private func actionRow(
        _ title: LocalizedStringKey, note: LocalizedStringKey?, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title)
                    .font(.callout)
                    .foregroundStyle(Theme.accentLabel)
                Spacer(minLength: 12)
                if let note {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .settingsRowPadding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var premiumBinding: Binding<Bool> {
        Binding(
            get: { premiumOverride },
            set: { newValue in
                // Same path as a real entitlement change, so toggling the
                // override off also trims tracked nutrients to the free set.
                // While ON, RootView skips the backend sync — otherwise
                // RevenueCat undid it on the next activation. OFF pins
                // nothing: the store's verdict returns on the next activation
                // (a live subscription brings premium back by itself).
                premiumOverride = newValue
                PremiumGate.applyEntitlement(newValue, settings: settings)
                try? context.save()
            }
        )
    }
}

#Preview {
    ZStack {
        AppBackground()
        SettingsTestCardPreviewHost()
    }
    .modelContainer(PreviewData.container)
}

private struct SettingsTestCardPreviewHost: View {
    @Environment(\.modelContext) private var context

    var body: some View {
        SettingsTestCard(settings: UserSettings.current(in: context))
            .padding(20)
    }
}
#endif
