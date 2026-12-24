import SwiftUI
import SwiftData

/// Live weigh-ins of both kinds as one list (`WeighIn.merged`): the typed
/// ones through `@Query`, the Apple Health readings from `HealthDeviceData`
/// (Observation re-renders the view when they change). The views' one way to
/// query weigh-ins, so a view never merges by hand.
///
/// `limit` caps the typed fetch and the merged list. The fetch alone is not
/// the top N: the N newest of the merged list can come from either kind.
@propertyWrapper
struct WeighInQuery: DynamicProperty {
    @Query private var typed: [WeightEntry]
    private let sinceKey: String?
    private let beforeKey: String?
    private let newestFirst: Bool
    private let limit: Int?

    /// Weigh-ins from `sinceKey` (inclusive) on — every one when it is nil.
    /// Day keys compare as strings in chronological order.
    ///
    /// No bound means no predicate at all, on purpose. With a predicate in
    /// its unbounded queries the weight screen, opened through
    /// `navigationDestination(isPresented:)` (`-weightScreen 1`), is taken as
    /// changed on every pass and re-renders without end — a blank screen at
    /// full CPU (seen 2026-12-24, iOS 26.5); without one it settles.
    init(since sinceKey: String? = nil, newestFirst: Bool = false, limit: Int? = nil) {
        var typed = FetchDescriptor<WeightEntry>(
            predicate: sinceKey.map { key in #Predicate { $0.dayKey >= key } },
            sortBy: [SortDescriptor(\.dayKey, order: newestFirst ? .reverse : .forward),
                     SortDescriptor(\.loggedAt, order: .reverse)]
        )
        typed.fetchLimit = limit
        _typed = Query(typed)
        self.sinceKey = sinceKey
        beforeKey = nil
        self.newestFirst = newestFirst
        self.limit = limit
    }

    /// The newest weigh-ins before `beforeKey` (exclusive), newest first.
    init(before beforeKey: String, limit: Int) {
        var typed = FetchDescriptor<WeightEntry>(
            predicate: #Predicate { $0.dayKey < beforeKey },
            sortBy: [SortDescriptor(\.dayKey, order: .reverse)]
        )
        typed.fetchLimit = limit
        _typed = Query(typed)
        sinceKey = nil
        self.beforeKey = beforeKey
        newestFirst = true
        self.limit = limit
    }

    @MainActor
    var wrappedValue: [WeighIn] {
        let imported = HealthDeviceData.shared.importedWeighIns.filter { reading in
            if let sinceKey, reading.dayKey < sinceKey { return false }
            if let beforeKey, reading.dayKey >= beforeKey { return false }
            return true
        }
        let merged = WeighIn.merged(typed: typed, imported: imported)
        let ordered = newestFirst ? Array(merged.reversed()) : merged
        return limit.map { Array(ordered.prefix($0)) } ?? ordered
    }
}
