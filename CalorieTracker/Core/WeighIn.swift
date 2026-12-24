import Foundation

/// One weigh-in as every screen and report reads it — a value copy of either
/// a `WeightEntry` (typed in the app; SwiftData, syncs through iCloud) or an
/// `ImportedWeighIn` (read from Apple Health; `HealthDeviceData`, stays on
/// this device). The two are stored apart, and this is the one shape that
/// hides it.
struct WeighIn: Identifiable, Equatable {
    let id: UUID
    let dayKey: String
    let loggedAt: Date
    let weightKg: Double
    /// True for a reading from Apple Health.
    let isImported: Bool

    init(_ entry: WeightEntry) {
        id = entry.id
        dayKey = entry.dayKey
        loggedAt = entry.loggedAt
        weightKg = entry.weightKg
        isImported = false
    }

    init(_ reading: ImportedWeighIn) {
        id = reading.id
        dayKey = reading.dayKey
        loggedAt = reading.loggedAt
        weightKg = reading.weightKg
        isImported = true
    }

    /// Which of two weigh-ins of one day is the day's weight: the one the
    /// person typed beats the one read from Health; within a kind the newest
    /// wins (lowest UUID on a tie, so every device picks the same one).
    func beats(_ other: WeighIn) -> Bool {
        if isImported != other.isImported { return other.isImported }
        if loggedAt != other.loggedAt { return loggedAt > other.loggedAt }
        return id.uuidString < other.id.uuidString
    }

    /// Both kinds as one list: one weigh-in per day (`beats`), oldest day
    /// first. `WeightStore` keeps a day to one row on this device; an iCloud
    /// merge can still bring a typed twin, or a typed entry for a day that
    /// has a Health reading, until the activation cleanup
    /// (`WeightStore.dedupeMerged`) — a list or chart must not show both.
    static func merged(typed: [WeightEntry], imported: [ImportedWeighIn]) -> [WeighIn] {
        var byDay: [String: WeighIn] = [:]
        for candidate in typed.map(WeighIn.init) + imported.map(WeighIn.init) {
            if let kept = byDay[candidate.dayKey], !candidate.beats(kept) { continue }
            byDay[candidate.dayKey] = candidate
        }
        return byDay.values.sorted { $0.dayKey < $1.dayKey }
    }
}
