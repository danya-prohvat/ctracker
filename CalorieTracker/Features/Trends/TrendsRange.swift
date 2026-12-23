import SwiftUI

/// Period the Trends tab looks back over. 7 days are free; 30 and 90 need
/// Premium (`PremiumGate.isTrendsRangeUnlocked`) and show a locked preview.
enum TrendsRange: Int, CaseIterable, Identifiable {
    case week = 7
    case month = 30
    case quarter = 90

    var id: Int { rawValue }
    var days: Int { rawValue }

    /// Segment title: "7 days" / "30 days" / "90 days".
    var label: LocalizedStringKey { "\(days) days" }

    /// Days one bar of the calories chart stands for. 90 single-day bars are
    /// three points wide on a phone, so the longest range averages by week.
    var bucketDays: Int { self == .quarter ? 7 : 1 }

    /// Range the tab opens on. DEBUG: `-trendsRange 7|30|90`.
    static var initial: TrendsRange {
        #if DEBUG
        if let picked = TrendsRange(rawValue: UserDefaults.standard.integer(forKey: "trendsRange")) {
            return picked
        }
        #endif
        return .week
    }

    /// First day key of the period ending on `endKey`.
    func startKey(endingOn endKey: String) -> String {
        let end = DayKey.date(from: endKey) ?? Date()
        let start = Calendar.current.date(byAdding: .day, value: -(days - 1), to: end) ?? end
        return DayKey.string(from: start)
    }

    /// "17 – 23 Dec" in the app language for the period's two ends.
    static func intervalLabel(startKey: String, endKey: String, locale: Locale) -> String {
        guard let start = DayKey.date(from: startKey), let end = DayKey.date(from: endKey) else { return "" }
        return (start..<max(end, start.addingTimeInterval(1)))
            .formatted(.interval.day().month(.abbreviated).locale(locale))
    }
}

/// Screens pushed inside the Trends tab's own stack. Registered once, on the
/// stack root (`TrendsView`) — a destination declared deeper jams the stack.
enum TrendsRoute: Hashable {
    /// The full weight screen (`WeightProgressView`), from the weight card.
    case weight
}
