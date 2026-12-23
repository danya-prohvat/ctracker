import Foundation
import SwiftData

/// One weigh-in (release 1.1). One entry per local day — kept unique in code
/// by `WeightStore` (fetch-before-insert; CloudKit forbids unique constraints).
@Model
final class WeightEntry {
    var id: UUID = UUID()
    /// Local calendar day, "yyyy-MM-dd" — the same key the diary uses.
    var dayKey: String = ""
    var loggedAt: Date = Date()
    /// Canonical kilograms; lbs are input/display only (`BodyUnits`).
    var weightKg: Double = 0
    /// UUID of the Apple Health sample this entry was imported from. Set only
    /// for imports, so they are never duplicated and never exported back.
    var healthSampleID: String? = nil

    init(id: UUID = UUID(), dayKey: String, loggedAt: Date = Date(),
         weightKg: Double, healthSampleID: String? = nil) {
        self.id = id
        self.dayKey = dayKey
        self.loggedAt = loggedAt
        self.weightKg = weightKg
        self.healthSampleID = healthSampleID
    }
}
