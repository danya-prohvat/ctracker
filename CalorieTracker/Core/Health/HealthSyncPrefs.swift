import Foundation
import HealthKit

/// Per-device state of the Apple Health sync. Lives in UserDefaults, not in
/// `UserSettings`: HealthKit authorisation is granted per device, so a synced
/// "on" would be a lie on the second device — and a model field would force
/// an iCloud schema redeploy.
enum HealthSyncPrefs {
    /// Read by the Settings UI through `@AppStorage`.
    static let enabledKey = "health.syncEnabled"
    private static let weightAnchorKey = "health.weightAnchor"
    private static let versionKey = "health.lastSyncVersion"
    private static let installKey = "health.installID"

    private static var defaults: UserDefaults { .standard }

    static var isEnabled: Bool {
        get { defaults.bool(forKey: enabledKey) }
        set { defaults.set(newValue, forKey: enabledKey) }
    }

    /// Stamped on every sample this install writes (`HealthClient.writerKey`).
    /// The reconcile pass removes a leftover sample only when it carries this
    /// stamp: this device wrote it for an entry it held, and the entry is now
    /// gone. Samples another device wrote are never judged from here — its
    /// diary may simply not have arrived over iCloud yet.
    static let installID: String = {
        if let id = defaults.string(forKey: installKey) { return id }
        let id = UUID().uuidString
        defaults.set(id, forKey: installKey)
        return id
    }()

    /// Where the last body-mass import stopped (`HKAnchoredObjectQuery`).
    /// Kept across off/on, so weigh-ins taken while sync was off still arrive.
    static var weightAnchor: HKQueryAnchor? {
        get {
            guard let data = defaults.data(forKey: weightAnchorKey) else { return nil }
            return try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data)
        }
        set {
            guard let newValue,
                  let data = try? NSKeyedArchiver.archivedData(
                    withRootObject: newValue, requiringSecureCoding: true
                  ) else {
                defaults.removeObject(forKey: weightAnchorKey)
                return
            }
            defaults.set(data, forKey: weightAnchorKey)
        }
    }

    /// `HKMetadataKeySyncVersion` for the next write: wall-clock milliseconds,
    /// forced to grow on this device. HealthKit replaces a sample only when
    /// the same sync identifier arrives with a *greater* version, and the
    /// clock keeps that true across the user's devices as well.
    static func nextVersion() -> Int64 {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let last = (defaults.object(forKey: versionKey) as? NSNumber)?.int64Value ?? 0
        let next = max(now, last + 1)
        defaults.set(NSNumber(value: next), forKey: versionKey)
        return next
    }
}
