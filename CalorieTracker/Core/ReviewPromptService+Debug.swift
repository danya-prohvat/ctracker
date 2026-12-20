#if DEBUG
import Foundation

/// Settings → Test helpers for the rating request.
extension ReviewPromptService {
    /// Bumps a counter by one day. The request itself still comes only from
    /// the real trigger: re-activate the app (open days) or log / edit an
    /// entry (logged and green days).
    static func debugAddDay(_ counter: ReviewCounter) {
        counter.count += 1
    }

    /// Clean slate: counters, used thresholds, the pause and a pending
    /// post-purchase request. The diary history is not imported again.
    static func debugResetAll() {
        ReviewCounter.allCases.forEach { $0.reset() }
        UserDefaults.standard.removeObject(forKey: lastRequestKey)
        UserDefaults.standard.removeObject(forKey: pendingPurchaseKey)
    }

    /// Whole hours left of the 3-day pause, nil when a request may go.
    static var debugPauseHoursLeft: Int? {
        let last = UserDefaults.standard.double(forKey: lastRequestKey)
        guard last > 0 else { return nil }
        let left = cooldown - (Date().timeIntervalSince1970 - last)
        return left > 0 ? Int((left / 3600).rounded(.up)) : nil
    }
}
#endif
