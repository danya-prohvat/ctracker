import Foundation

/// Result of a successful barcode lookup, ready to prefill the new-product form
/// (spec §7). All nutrition values are per 100 of the basis unit (g or ml);
/// micros are keyed by `NutrientDef.id` and expressed in our fixed catalog units.
struct ScanPrefill {
    var name: String
    var basis: Basis
    var calories: Double
    var protein: Double
    var fat: Double
    var carbs: Double
    var micros: [String: Double]
    var barcode: String

    /// The card came with nutrition values. One without them (a half-filled
    /// Open Food Facts entry) leaves all the typing to the person, so it is
    /// not what the free daily scan counts (`ScanAllowance`).
    var hasNutrition: Bool {
        calories > 0 || protein > 0 || fat > 0 || carbs > 0 || !micros.isEmpty
    }
}
