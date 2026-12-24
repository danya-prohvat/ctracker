import SwiftUI
import SwiftData

/// Destructive "Delete all data" row (section "Data") with the native
/// confirmation alert (prototype: centered dialog with Cancel / Delete).
struct SettingsDeleteCard: View {
    @Environment(\.modelContext) private var context

    let settings: UserSettings

    @State private var showConfirm = false

    var body: some View {
        Button {
            showConfirm = true
        } label: {
            // A row in the "Data" section like every other action (user
            // decision 2026-11-12), red title, no chevron — it opens an alert.
            SettingsRowLabel(
                icon: "trash", tint: Theme.tileRed, title: "Delete all data",
                showsChevron: false, titleColor: Theme.destructive
            )
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: Theme.cornerRadius)
        .alert("Delete all data?", isPresented: $showConfirm) {
            Button("Delete", role: .destructive) { deleteAllData() }
            Button("Cancel", role: .cancel) {}
        } message: {
            // What actually gets wiped depends on the store THIS launch runs
            // with, not the toggle — the toggle only applies after a restart,
            // and per-object deletes export to iCloud only from a cloud store.
            if HealthSync.isOn {
                // Whole sentences, joined: Apple Health sync removes what the
                // app saved there as well, and the alert has to say so.
                erasedText + Text(verbatim: " ")
                    + Text("The food and weigh-ins this app saved to Apple Health are removed too.")
            } else {
                erasedText
            }
        }
    }

    private var erasedText: Text {
        CloudSync.cloudStoreOpened
            ? Text("This erases all products, diary entries and settings on this device and in iCloud.")
            : Text("This erases all products, diary entries and settings on this device.")
    }

    /// Wipe the *data* (products, diary, goals, body profile, nutrient
    /// tracking) and keep the device/account *preferences*: `onboardingCompleted`
    /// (onboarding shows only once, spec §8), `isPremium` (mirrors the paid
    /// entitlement), `iCloudSyncEnabled` (see below), `languageCode`,
    /// `unitSystem` and the legacy scan counters (fix 2026-10-10: the units
    /// snapped to the device default instead of the user's choice).
    private func deleteAllData() {
        // Object-by-object, not `context.delete(model:)`: batch deletes bypass
        // the CloudKit export pipeline, so the synced copies would survive in
        // iCloud and merge right back on the next launch.
        for product in (try? context.fetch(FetchDescriptor<Product>())) ?? [] {
            context.delete(product)
        }
        for entry in (try? context.fetch(FetchDescriptor<DiaryEntry>())) ?? [] {
            context.delete(entry)
        }
        // Release 1.1 data: saved meals, weigh-ins of both kinds (typed and
        // read from Apple Health) and the stored activity — the last two
        // are in this device's own file (`HealthDeviceData`).
        for meal in (try? context.fetch(FetchDescriptor<SavedMeal>())) ?? [] {
            context.delete(meal)
        }
        WeightStore.deleteAll(in: context)
        ActivityStore.deleteAll()

        settings.calorieGoal = 2000
        settings.proteinGoal = 150
        settings.fatGoal = 67
        settings.carbGoal = 200
        settings.enabledNutrients = NutrientCatalog.all.map(\.id)
            .filter { NutrientCatalog.defaultEnabled.contains($0) }
        settings.nutrientGoalOverrides = [:]
        settings.nutrientTrackingLog = []
        settings.netCarbsEnabled = false
        settings.notificationsEnabled = false
        settings.clearBodyProfile()
        // iCloudSyncEnabled intentionally survives: it's an explicit user
        // choice. Re-enabling it here would silently resurrect the wiped data
        // from iCloud on the next launch (and re-upload future data) for a
        // user who deliberately opted out of sync.
        // isPremium intentionally survives — wiping local data does not
        // cancel the subscription.
        settings.onboardingCompleted = true

        MealReminderScheduler.cancelAll()
        ReengagementNotificationService.cancelAll()
        WeeklySummaryScheduler.cancelAll()
        try? context.save()
        DataEvents.post(.allDataDeleted)
        CloudSync.refresh(in: context)
    }
}
