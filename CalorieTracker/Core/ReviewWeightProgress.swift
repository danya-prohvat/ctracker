import Foundation
import SwiftData

/// Weight progress as a reason for the App Store rating request (owner's
/// request 2026-12-24), next to the three day counters (`ReviewCounter`).
///
/// Milestones on the way from the first weigh-in to the target weight:
/// 1 — the first kilogram, 2 — a quarter of the way, 3 — half of it,
/// 4 — the goal is reached, as the weight card says it. A quarter or a half
/// shorter than a kilogram counts together with the first kilogram: a few
/// hundred grams are a day's noise, not progress.
///
/// A milestone counts only at the moment a weigh-in the person typed moves
/// the level up (`ReviewPromptService.weightLogged` compares the level before
/// and after the save), so a weigh-in that went the other way never asks —
/// whatever this device remembers. Readings from Apple Health arrive in the
/// background and never ask. A milestone that had to wait (the pause) is a
/// reason only while the weight still holds it. Per-device state in
/// UserDefaults, like the counters: a level once used is not asked for
/// again — until the target weight changes, which starts the way over.
@MainActor
enum ReviewWeightProgress {
    static let goalReached = 4
    private static let firstStepKg = 1.0

    // MARK: - Level

    /// The level of the weight the card shows right now, 0…4.
    static func level(in context: ModelContext) -> Int {
        level(of: WeightProgress.make(first: WeightStore.first(in: context),
                                      latest: WeightStore.latest(in: context),
                                      settings: UserSettings.current(in: context)))
    }

    /// 0 without a lose / gain goal, without a second weigh-in, when the
    /// first weigh-in already lies past the target, and while the weight has
    /// not moved toward the goal.
    static func level(of progress: WeightProgress?) -> Int {
        guard let progress, progress.hasWeighIns, let goal = progress.goal else { return 0 }
        let losing = goal.direction == .lose
        let total = losing ? progress.startKg - goal.targetKg : goal.targetKg - progress.startKg
        let done = losing ? progress.startKg - progress.currentKg : progress.currentKg - progress.startKg
        guard total > 0, done > 0 else { return 0 }
        if goal.isReached { return goalReached }
        // Weights carry one decimal; the margin absorbs binary rounding.
        return [firstStepKg, max(firstStepKg, total / 4), max(firstStepKg, total / 2)]
            .filter { done + 0.0001 >= $0 }.count
    }

    // MARK: - State

    /// The highest level a typed weigh-in has reached on this device.
    static var reached: Int {
        get { UserDefaults.standard.integer(forKey: reachedKey) }
        set { UserDefaults.standard.set(newValue, forKey: reachedKey) }
    }

    /// Every level up to this one has been used by a request.
    static var consumed: Int {
        get { UserDefaults.standard.integer(forKey: consumedKey) }
        set { UserDefaults.standard.set(newValue, forKey: consumedKey) }
    }

    /// A reached milestone waits for a request, and the weight still holds
    /// it. A milestone that slipped away while it waited (the weight went
    /// back, the goal is gone) is no reason to ask; it counts again when a
    /// weigh-in brings the weight back to it.
    static func hasPending(in context: ModelContext) -> Bool {
        reached > consumed && level(in: context) >= reached
    }

    static func record(level: Int) {
        if level > reached { reached = level }
    }

    /// One request closes every milestone reached so far.
    static func consumeReached() {
        if reached > consumed { consumed = reached }
    }

    /// A new target weight is a new way to walk: its milestones count again.
    /// The first target this device sees only gets remembered.
    static func startOver(ifNewTarget targetKg: Double?) {
        guard let targetKg, targetKg > 0 else { return }
        let known = UserDefaults.standard.double(forKey: targetKey)
        guard abs(known - targetKg) >= 0.05 else { return }
        if known > 0 { reset() }
        UserDefaults.standard.set(targetKg, forKey: targetKey)
    }

    static func reset() {
        [reachedKey, consumedKey, targetKey].forEach(UserDefaults.standard.removeObject)
    }

    private static let reachedKey = "review.v2.weight.reached"
    private static let consumedKey = "review.v2.weight.consumed"
    private static let targetKey = "review.v2.weight.targetKg"
}
