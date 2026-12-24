import SwiftUI
import SwiftData

/// Invisible change signal for the Trends tab. The screen's numbers come
/// from `TrendsMath` (one fetch per reload), so nothing here is displayed —
/// it only notices that something a reload reads has changed and asks the
/// tab to recompute: the queries watch the diary and the typed weigh-ins
/// inside the window (a log on another device arriving through iCloud, a
/// weigh-in on the pushed weight screen), `HealthDeviceData.revision` the
/// activity and the weigh-ins read from Apple Health.
struct TrendsDataWatcher: View {
    @Query private var entries: [DiaryEntry]
    @Query private var weights: [WeightEntry]
    private let onChange: () -> Void

    /// `sinceKey`: first day of the longest range. Give the view that key as
    /// its `.id`, so a new day re-seeds the predicates.
    init(sinceKey: String, onChange: @escaping () -> Void) {
        _entries = Query(filter: #Predicate<DiaryEntry> { $0.dayKey >= sinceKey })
        _weights = Query(filter: #Predicate<WeightEntry> { $0.dayKey >= sinceKey })
        self.onChange = onChange
    }

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .onChange(of: signature) { onChange() }
            .onChange(of: HealthDeviceData.shared.revision) { onChange() }
    }

    /// Order-independent fingerprint of the queried records: which exist
    /// and the one value of each that can change.
    private var signature: Int {
        var total = 0
        for entry in entries { total &+= Self.hash(entry.id, entry.quantity) }
        for entry in weights { total &+= Self.hash(entry.id, entry.weightKg) }
        return total
    }

    private static func hash(_ id: UUID, _ value: Double) -> Int {
        var hasher = Hasher()
        hasher.combine(id)
        hasher.combine(value)
        return hasher.finalize()
    }
}
