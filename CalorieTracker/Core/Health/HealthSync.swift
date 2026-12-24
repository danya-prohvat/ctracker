import Foundation
import SwiftData

/// Apple Health sync (release 1.1). Off by default, free, per device.
///
/// When on: every logged food goes to Health (calories, macros and the
/// nutrients tracked that day), weigh-ins go both ways, and the active
/// energy Health holds for recent days is stored through `ActivityStore`,
/// where `CalorieBudget` adds it to the day's budget.
///
/// What is read from Health — active energy and other sources' weigh-ins —
/// is kept on this device only, outside SwiftData (`HealthDeviceData`), and
/// never reaches iCloud (user decision 2026-12-24).
///
/// The app's writers know nothing about Health — they post `DataEvents`, and
/// this type listens. Everything here is a silent no-op while the switch is
/// off or Health does not exist on the device. The SwiftData side runs on the
/// main actor; the HealthKit calls (`HealthClient`) run off it, one job at a
/// time (`HealthQueue`), so logging never waits for Health.
@MainActor
enum HealthSync {
    enum EnableResult {
        case enabled
        /// The user did not allow saving calories — the switch stays off.
        case denied
        case unavailable
    }

    static let queue = HealthQueue()
    /// The main context, handed over on every activation; the jobs that
    /// read or write SwiftData use it.
    static var context: ModelContext?
    private static var started = false

    /// False on a device without Apple Health (or where it is restricted).
    static var isAvailable: Bool {
        #if DEBUG
        // `-healthUnavailable 1`: the "no Health on this device" state.
        if UserDefaults.standard.bool(forKey: "healthUnavailable") { return false }
        #endif
        return HealthClient.isAvailable
    }

    /// The one check every path starts with.
    static var isOn: Bool { isAvailable && HealthSyncPrefs.isEnabled }

    // MARK: - App hooks (called from RootView)

    /// Called once at launch: start listening to `DataEvents`.
    static func start() {
        guard !started else { return }
        started = true
        HealthSyncPrefs.claimDevice()
        DataEvents.observe { handle($0) }
    }

    /// Called on every scene activation: catch up in both directions.
    static func appBecameActive(in context: ModelContext) {
        self.context = context
        HealthSyncPrefs.claimDevice()
        guard isOn else { return }
        // Access taken away in the Health app since the last run: the switch
        // must not keep saying "On" while nothing is saved.
        guard HealthClient.canWriteFood else {
            disable()
            return
        }
        HealthObservers.start()
        refresh()
    }

    // MARK: - The switch

    /// Asks for access (the system sheet appears the first time) and, when
    /// saving calories is allowed, switches sync on and catches up.
    static func enable(in context: ModelContext) async -> EnableResult {
        guard isAvailable else { return .unavailable }
        self.context = context
        await HealthClient.requestAccess()
        guard HealthClient.canWriteFood else { return .denied }
        HealthSyncPrefs.isEnabled = true
        HealthObservers.start()
        refresh()
        return .enabled
    }

    /// Stops syncing. What is already in Health stays there — it is the
    /// user's record; they can remove it in Health → Sources.
    static func disable() {
        HealthSyncPrefs.isEnabled = false
        HealthObservers.stop()
    }

    // MARK: - App → Health

    private static func handle(_ event: DataEvents.Event) {
        guard isOn else { return }
        switch event {
        case .entryLogged(let entry):
            guard let snapshot = snapshot(of: entry) else { return }
            queue.run { await HealthClient.saveFood([snapshot]) }
        case .entryChanged(let entry):
            guard let snapshot = snapshot(of: entry) else { return }
            queue.run { await HealthClient.replaceFood(snapshot) }
        case .entryDeleted(let id, _):
            queue.run { await HealthClient.deleteFood(entryID: id) }
        case .weightLogged(let entry):
            // Always a weigh-in typed in the app: a reading that came from
            // Health is another type (`ImportedWeighIn`), posts no event
            // and so is never sent back.
            let snapshot = HealthWeightSnapshot(entry: entry)
            queue.run { await HealthClient.saveWeight([snapshot]) }
        case .weightDeleted(let id):
            queue.run { await HealthClient.deleteWeight(entryID: id) }
        case .allDataDeleted:
            // The diary is gone, so its mirror goes too (user data from
            // other sources stays). The stored activity was wiped as well —
            // read the recent days back.
            queue.run {
                await HealthClient.deleteEverythingWritten()
                await refreshActivity()
            }
        }
    }

    private static func snapshot(of entry: DiaryEntry) -> HealthFoodSnapshot? {
        guard let context = entry.modelContext ?? context else { return nil }
        let tracked = UserSettings.current(in: context).enabledNutrientIDs(on: entry.dayKey)
        return HealthFoodSnapshot(entry: entry, trackedIDs: tracked)
    }
}
