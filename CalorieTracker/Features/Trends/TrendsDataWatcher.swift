import SwiftUI
import SwiftData

/// Invisible change signal for the Trends tab. The screen's numbers come
/// from `TrendsMath` (one fetch per reload), so nothing here is displayed —
/// the three queries only notice that the diary, the stored activity or the
/// weigh-ins inside the window changed (a log on another device arriving
/// through iCloud, a Health import, a weigh-in on the pushed weight screen)
/// and ask the tab to recompute.
struct TrendsDataWatcher: View {
    @Query private var entries: [DiaryEntry]
    @Query private var activity: [DayActivity]
    @Query private var weights: [WeightEntry]
    private let onChange: () -> Void

    /// `sinceKey`: first day of the longest range. Give the view that key as
    /// its `.id`, so a new day re-seeds the predicates.
    init(sinceKey: String, onChange: @escaping () -> Void) {
        _entries = Query(filter: #Predicate<DiaryEntry> { $0.dayKey >= sinceKey })
        _activity = Query(filter: #Predicate<DayActivity> { $0.dayKey >= sinceKey })
        _weights = Query(filter: #Predicate<WeightEntry> { $0.dayKey >= sinceKey })
        self.onChange = onChange
    }

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .onChange(of: signature) { onChange() }
    }

    /// Order-independent fingerprint of everything a reload would read:
    /// which records exist and the one value of each that can change.
    private var signature: Int {
        var total = 0
        for entry in entries { total &+= Self.hash(entry.id, entry.quantity) }
        for record in activity { total &+= Self.hash(record.id, record.activeKcal) }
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
