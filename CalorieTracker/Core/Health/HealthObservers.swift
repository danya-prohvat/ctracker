import Foundation
import HealthKit

/// Foreground-only watch on Apple Health: while the app is open, new active
/// energy (the watch syncing after a walk) or a new weigh-in (stepping on a
/// smart scale) is picked up without waiting for the next activation. No
/// background delivery — that would need an extra capability, and the app
/// has nothing to do with the data while it is closed.
@MainActor
enum HealthObservers {
    private static var query: HKObserverQuery?
    private static var pending: Task<Void, Never>?

    static func start() {
        guard query == nil else { return }
        let descriptors = [HealthClient.activeEnergyType, HealthClient.bodyMassType].map {
            HKQueryDescriptor(sampleType: $0, predicate: nil)
        }
        let observer = HKObserverQuery(queryDescriptors: descriptors) { _, _, completion, error in
            completion()
            Task { @MainActor in
                // A query that reported an error is dead: drop it, the next
                // activation starts a fresh one.
                if error == nil { scheduleRefresh() } else { stop() }
            }
        }
        query = observer
        HealthClient.store.execute(observer)
    }

    static func stop() {
        if let query { HealthClient.store.stop(query) }
        query = nil
        pending?.cancel()
        pending = nil
    }

    /// The watch delivers active energy in bursts of small samples; one read
    /// a few seconds after the first of them covers the whole burst.
    private static func scheduleRefresh() {
        guard pending == nil else { return }
        pending = Task {
            try? await Task.sleep(for: .seconds(3))
            // A cancelled wait belongs to a stopped watch: leave `pending`
            // alone, a restarted watch may already own it.
            guard !Task.isCancelled else { return }
            pending = nil
            HealthSync.healthDataChanged()
        }
    }
}
