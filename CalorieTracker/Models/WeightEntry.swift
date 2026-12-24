import Foundation
import SwiftData

/// One weigh-in the person typed in the app (release 1.1). A SwiftData
/// model, so it follows them through iCloud. One entry per local day — kept
/// unique in code by `WeightStore` (fetch-before-insert; CloudKit forbids
/// unique constraints). A weigh-in read from Apple Health is not a model at
/// all: an `ImportedWeighIn` in `HealthDeviceData`, which never leaves the
/// device; the screens read both as `WeighIn`.
@Model
final class WeightEntry {
    var id: UUID = UUID()
    /// Local calendar day, "yyyy-MM-dd" — the same key the diary uses.
    var dayKey: String = ""
    var loggedAt: Date = Date()
    /// Canonical kilograms; lbs are input/display only (`BodyUnits`).
    var weightKg: Double = 0

    init(id: UUID = UUID(), dayKey: String, loggedAt: Date = Date(), weightKg: Double) {
        self.id = id
        self.dayKey = dayKey
        self.loggedAt = loggedAt
        self.weightKg = weightKg
    }
}
