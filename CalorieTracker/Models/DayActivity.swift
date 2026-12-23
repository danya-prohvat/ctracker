import Foundation
import SwiftData

/// Active energy burned on one local day, as last read from Apple Health
/// (release 1.1). Stored so past days keep the budget they had — history is
/// never recomputed — and so a device without Health access shows the same
/// numbers. One record per day, kept unique in code by `ActivityStore`.
@Model
final class DayActivity {
    var id: UUID = UUID()
    var dayKey: String = ""
    var activeKcal: Double = 0
    var updatedAt: Date = Date()

    init(id: UUID = UUID(), dayKey: String, activeKcal: Double, updatedAt: Date = Date()) {
        self.id = id
        self.dayKey = dayKey
        self.activeKcal = activeKcal
        self.updatedAt = updatedAt
    }
}
