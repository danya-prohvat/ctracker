import Foundation

/// The three counters behind the App Store rating request (user decision
/// 2026-12-20). Per-device state in UserDefaults — rating prompts are a
/// device concern and must not sync via CloudKit.
enum ReviewCounter: String, CaseIterable {
    /// Distinct local days the app became active (in total, not in a row).
    case openDays
    /// Distinct days with at least one diary entry.
    case loggedDays
    /// Distinct days whose total reached the green zone (75–105 % of the goal).
    case greenDays

    var milestones: ReviewMilestones {
        switch self {
        case .openDays: return ReviewMilestones(listed: [3, 7, 14, 21, 30], step: 30)
        case .loggedDays: return ReviewMilestones(listed: [2, 5, 10, 20], step: 30)
        case .greenDays: return ReviewMilestones(listed: [2, 5, 10], step: 15)
        }
    }

    /// Current value — the source of truth for the thresholds.
    var count: Int {
        get { defaults.integer(forKey: key("count")) }
        nonmutating set { defaults.set(newValue, forKey: key("count")) }
    }

    /// Every threshold ≤ this value has been used up by a request.
    var consumedUpTo: Int {
        get { defaults.integer(forKey: key("consumed")) }
        nonmutating set { defaults.set(newValue, forKey: key("consumed")) }
    }

    /// The next threshold no request has used yet.
    var nextThreshold: Int { milestones.next(after: consumedUpTo) }

    /// A reached threshold waits for a request.
    var hasPending: Bool { milestones.hasPending(count: count, consumedUpTo: consumedUpTo) }

    /// One request closes every threshold reached so far (rule 4), so the
    /// next one is strictly above the current count.
    func consumeReached() {
        consumedUpTo = count
    }

    /// Counts `day` (a `DayKey`) once; repeated calls for it are no-ops.
    func record(day: String) {
        var days = Set(defaults.stringArray(forKey: key("days")) ?? [])
        guard days.insert(day).inserted else { return }
        defaults.set(Array(days), forKey: key("days"))
        count += 1
    }

    /// One-time import from the diary history (`ReviewPromptMigration`).
    func seed(days: [String]) {
        defaults.set(days, forKey: key("days"))
        count = days.count
    }

    func reset() {
        for field in ["count", "consumed", "days"] {
            defaults.removeObject(forKey: key(field))
        }
    }

    private var defaults: UserDefaults { .standard }

    private func key(_ field: String) -> String { "review.v2.\(rawValue).\(field)" }
}
