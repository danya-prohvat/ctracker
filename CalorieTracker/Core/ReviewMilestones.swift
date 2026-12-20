import Foundation

/// Thresholds of one review counter (user decision 2026-12-20): an explicit
/// ascending list, then a fixed step after its last value — e.g. 3, 7, 14,
/// 21, 30, then every 30 → 60, 90, 120…
struct ReviewMilestones {
    /// Ascending, non-empty.
    let listed: [Int]
    let step: Int

    /// The smallest threshold strictly greater than `count`.
    func next(after count: Int) -> Int {
        if let hit = listed.first(where: { $0 > count }) { return hit }
        let last = listed.last ?? 0
        return last + ((count - last) / step + 1) * step
    }

    /// True when some threshold lies in `consumedUpTo + 1 ... count`: the
    /// counter reached it ("equal or greater") and no request used it yet.
    func hasPending(count: Int, consumedUpTo: Int) -> Bool {
        next(after: consumedUpTo) <= count
    }
}
