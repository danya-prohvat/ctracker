import Foundation

/// One of the app's own samples as Health holds it (`HealthClient.written`).
struct HealthWritten: Sendable {
    let value: Double
    let isFromThisInstall: Bool
}

/// What the catch-up pass does with one entry, decided apart from HealthKit
/// and SwiftData. `Kind` is the sample type.
enum HealthMirror {
    struct Plan<Kind: Hashable> {
        /// Kinds to save: missing in Health, or holding a value of ours that
        /// is no longer right (the sync identifier turns that into a replace).
        var write: Set<Kind> = []
        /// Kinds of ours that should no longer be there.
        var remove: Set<Kind> = []
    }

    /// Compares what the app would write for an entry now with what Health
    /// holds for it. Only samples of this install are replaced or removed.
    ///
    /// A sample of another install with a different value means that device
    /// knows a newer version of the entry (its edit has not come over iCloud
    /// yet) — then nothing is added: a missing nutrient counted from the old
    /// amount would mix two versions of one food. Our own samples are still
    /// repaired: this device wrote them from its diary, so when the two
    /// differ it is the sample that is behind.
    static func plan<Kind: Hashable>(wanted: [Kind: Double], written: [Kind: HealthWritten],
                                     tolerance: [Kind: Double] = [:]) -> Plan<Kind> {
        var plan = Plan<Kind>()
        var missing: Set<Kind> = []
        var isNewerElsewhere = false
        for (kind, value) in wanted {
            guard let held = written[kind] else {
                missing.insert(kind)
                continue
            }
            if isSame(held.value, value, tolerance: tolerance[kind] ?? 0) { continue }
            if held.isFromThisInstall {
                plan.write.insert(kind)
            } else {
                isNewerElsewhere = true
            }
        }
        if !isNewerElsewhere { plan.write.formUnion(missing) }
        for (kind, held) in written where wanted[kind] == nil && held.isFromThisInstall {
            plan.remove.insert(kind)
        }
        return plan
    }

    /// Samples this install wrote whose entry is not among the ones just
    /// read, by entry. Another install's samples are left alone — see
    /// `HealthSyncPrefs.installID`.
    static func leftovers<Kind: Hashable>(in written: [UUID: [Kind: HealthWritten]],
                                          held: Set<UUID>) -> [UUID: Set<Kind>] {
        var result: [UUID: Set<Kind>] = [:]
        for (id, samples) in written where !held.contains(id) {
            let own = samples.filter(\.value.isFromThisInstall)
            if !own.isEmpty { result[id] = Set(own.keys) }
        }
        return result
    }

    /// Packs groups into transactions of about `limit` objects without ever
    /// splitting a group: one entry reaches Health whole or not at all.
    static func chunks<Object>(of groups: [[Object]], limit: Int) -> [[Object]] {
        var result: [[Object]] = []
        var current: [Object] = []
        for group in groups where !group.isEmpty {
            if !current.isEmpty, current.count + group.count > limit {
                result.append(current)
                current = []
            }
            current += group
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    /// `tolerance` is absolute; the relative part only absorbs the rounding
    /// of unit conversion, so it works for micrograms and grams alike.
    private static func isSame(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= max(tolerance, 1e-6 * max(abs(a), abs(b)))
    }
}
