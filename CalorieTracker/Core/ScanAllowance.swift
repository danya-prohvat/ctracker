import Foundation

/// The free tier of the barcode scanner (owner decision 2026-12-25, replaces
/// "free and unlimited" of 2026-12-20): `PremiumGate.freeScansPerDay` scan a
/// day is free, more needs Premium.
///
/// A scan is a barcode the online database answered with a product and its
/// nutrition values — what 1.0.2 counted, minus the empty cards that leave
/// the typing to the person. A product already in "My products", a code
/// nobody knows and an empty card cost nothing, and neither does the camera: past the free
/// scan the form still opens with everything that was found, and only saving
/// or logging it leads to the paywall (`NewProductForm.scanLocked`).
///
/// State is per device, in UserDefaults like the rating-request state: the
/// barcodes found today, in order. Those within the free count stay free all
/// day, so scanning the same product again never locks it. The legacy
/// `UserSettings.dailyScanCount` fields stay untouched.
enum ScanAllowance {
    private static let dayKey = "scan.v2.dayKey"
    private static let codesKey = "scan.v2.foundCodes"

    /// One call per online lookup that brought nutrition (`AddFoodScanFlow`).
    /// Premium is not counted, so a subscription that lapses starts the day
    /// clean.
    static func noteFound(barcode: String, settings: UserSettings) {
        guard !barcode.isEmpty, !PremiumGate.isPremium(settings: settings) else { return }
        var codes = foundToday
        guard !codes.contains(barcode) else { return }
        codes.append(barcode)
        let defaults = UserDefaults.standard
        defaults.set(DayKey.today, forKey: dayKey)
        defaults.set(codes, forKey: codesKey)
    }

    /// True for a product a scan found past today's free ones. A barcode the
    /// online database did not answer today (a typed-in product, "not
    /// found") is never locked.
    static func isLocked(barcode: String?, settings: UserSettings?) -> Bool {
        guard let barcode, let settings,
              let position = foundToday.firstIndex(of: barcode) else { return false }
        return !PremiumGate.isScanFree(position: position, settings: settings)
    }

    /// Barcodes found online today, first scan first; empty on a new day.
    static var foundToday: [String] {
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: dayKey) == DayKey.today else { return [] }
        return defaults.stringArray(forKey: codesKey) ?? []
    }

    #if DEBUG
    /// Settings → Test → "Scans: reset today".
    static func reset() {
        UserDefaults.standard.removeObject(forKey: dayKey)
        UserDefaults.standard.removeObject(forKey: codesKey)
    }
    #endif
}
