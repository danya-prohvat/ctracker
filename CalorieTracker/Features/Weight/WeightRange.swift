import SwiftUI

/// History span of the weight chart. The last 30 days are free for everyone
/// (the same window as the diary, `PremiumGate.isDayUnlocked`); 90 days and
/// the whole history belong to Premium's "full history" (`.deepHistory`).
enum WeightRange: String, CaseIterable, Identifiable {
    case month
    case quarter
    case all

    var id: String { rawValue }

    /// Days shown, today included; nil = everything.
    var days: Int? {
        switch self {
        case .month: return PremiumGate.freeHistoryDays
        case .quarter: return 90
        case .all: return nil
        }
    }

    var label: LocalizedStringKey {
        switch self {
        case .month: return "\(PremiumGate.freeHistoryDays) days"
        case .quarter: return "\(90) days"
        case .all: return "All"
        }
    }

    func isUnlocked(settings: UserSettings?) -> Bool {
        guard self != .month else { return true }
        guard let settings else { return false }
        return PremiumGate.isUnlocked(.deepHistory, settings: settings)
    }

    /// First day key of the span (inclusive). `DayKey.beginning` sorts before
    /// every real day, so "all" is still a predicate, not an open fetch.
    func sinceKey(todayKey: String, calendar: Calendar = .current) -> String {
        guard let days, let today = DayKey.date(from: todayKey),
              let start = calendar.date(byAdding: .day, value: -(days - 1), to: today)
        else { return DayKey.beginning }
        return DayKey.string(from: start)
    }
}

/// What the log sheet opens for. Identifiable so it drives
/// `.adaptiveSheet(item:)`; a fresh id per request re-creates the sheet.
struct WeightLogRequest: Identifiable {
    let id = UUID()
    var dayKey: String = DayKey.today
    /// The progress screen lets the user pick a past day; the Today card
    /// and a tapped row are fixed to their day.
    var allowsDatePick = false
}
